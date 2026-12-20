import React, { useMemo, useRef, useState } from 'react';
import { safeJson } from '../lib/api';
import {
  Download,
  Loader2,
  Play,
  SlidersHorizontal,
  AlertCircle,
  Plus,
  Trash2,
  Gauge,
  Save,
  FolderOpen,
  X,
  CheckCircle2,
} from 'lucide-react';
import {
  CODEC_LABELS,
  CONTAINERS,
  PRESETS,
  SPEEDS,
  buildCompressCliCommand,
  formatBytes,
  formatDuration,
  type CodecId,
  type ContainerId,
  type SpeedId,
} from '../shared/presets';
import { cancelJob, subscribeJob, type LiveProgress } from '../hooks/useJobProgress';
import { CommandBox } from './CommandBox';

export interface CompressOptions {
  presetId: string;
  codec: CodecId;
  crf: number;
  speed: SpeedId;
  height: number;
  fps: number;
  audioMode: 'bitrate' | 'copy' | 'none';
  audioBitrate: number;
  targetMb: number;
  format: ContainerId;
  trimStart: string;
  trimEnd: string;
  deint: boolean;
  autocrop: boolean;
  lanczos: boolean;
  stripMeta: boolean;
}

interface SavedProfile {
  name: string;
  options: CompressOptions;
}

interface CompressResult {
  jobId: string;
  sourceName: string;
  filename: string;
  url: string;
  downloadUrl: string;
  originalSize: number;
  outputSize: number;
  savedBytes: number;
  savedPercent: number;
  elapsedSec: number;
  playableInBrowser: boolean;
  output: {
    duration: number;
    video: { codec: string; width: number; height: number; fps: number } | null;
  };
}

interface QueueItem {
  id: string;
  file: File;
  status: 'pending' | 'running' | 'done' | 'error' | 'cancelled';
  jobId?: string;
  stage?: string;
  progress: LiveProgress;
  result?: CompressResult;
  error?: string;
}

interface CompressViewProps {
  lang: 'fa' | 'en';
  encoders: Record<string, boolean>;
  serverCores: number;
  customPresets?: typeof PRESETS;
  selectedPresetOverride?: string | null;
  onPresetApplied?: () => void;
}

const PROFILES_KEY = 'vc_saved_profiles_v1';

function loadProfiles(): SavedProfile[] {
  try {
    const raw = localStorage.getItem(PROFILES_KEY);
    return raw ? JSON.parse(raw) : [];
  } catch {
    return [];
  }
}

export const CompressView: React.FC<CompressViewProps> = ({
  lang,
  encoders,
  serverCores,
  customPresets,
  selectedPresetOverride,
  onPresetApplied,
}) => {
  const activePresets = customPresets && customPresets.length > 0 ? customPresets : PRESETS;
  const fa = lang === 'fa';
  const inputRef = useRef<HTMLInputElement>(null);
  const [queue, setQueue] = useState<QueueItem[]>([]);
  const [parallelJobs, setParallelJobs] = useState<number>(Math.min(3, Math.max(1, serverCores)));
  const [batchRunning, setBatchRunning] = useState<boolean>(false);
  const [showAdvanced, setShowAdvanced] = useState<boolean>(false);
  const [previewItem, setPreviewItem] = useState<CompressResult | null>(null);

  const [presetId, setPresetId] = useState<string>('balanced');
  const [codec, setCodec] = useState<CodecId>('x265');
  const [crf, setCrf] = useState<number>(26);
  const [speed, setSpeed] = useState<SpeedId>('fast');
  const [height, setHeight] = useState<number>(720);
  const [fps, setFps] = useState<number>(0);
  const [audioMode, setAudioMode] = useState<'bitrate' | 'copy' | 'none'>('bitrate');
  const [audioBitrate, setAudioBitrate] = useState<number>(96);
  const [targetMb, setTargetMb] = useState<number>(0);
  const [format, setFormat] = useState<ContainerId>('mp4');
  const [trimStart, setTrimStart] = useState<string>('');
  const [trimEnd, setTrimEnd] = useState<string>('');
  const [deint, setDeint] = useState<boolean>(true);
  const [autocrop, setAutocrop] = useState<boolean>(false);
  const [lanczos, setLanczos] = useState<boolean>(false);
  const [stripMeta, setStripMeta] = useState<boolean>(false);

  const [profiles, setProfiles] = useState<SavedProfile[]>(() => loadProfiles());
  const [profileName, setProfileName] = useState<string>('');
  const [estBusy, setEstBusy] = useState<boolean>(false);
  const [estError, setEstError] = useState<string | null>(null);
  const [estimate, setEstimate] = useState<{
    originalBytes: number;
    estimatedBytes: number;
    savedPercent: number;
    estimatedTimeSec: number;
    speedX: number;
    sampleSec: number;
  } | null>(null);

  const selectPreset = (id: string) => {
    const p = activePresets.find((x) => x.id === id);
    if (!p) return;
    setPresetId(p.id);
    setCodec(p.codec);
    setCrf(p.crf);
    setSpeed(p.speed);
    setHeight(p.height);
    setFps(p.fps);
    setAudioMode('bitrate');
    setAudioBitrate(p.audioBitrate);
    setTargetMb(p.targetMb);
    setFormat(p.defaultExt);
    setEstimate(null);
  };

  React.useEffect(() => {
    if (selectedPresetOverride) {
      selectPreset(selectedPresetOverride);
      onPresetApplied?.();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selectedPresetOverride]);

  const codecAvailable = (c: CodecId): boolean => {
    if (c === 'x264') return encoders.libx264 !== false;
    if (c === 'x265') return encoders.libx265 !== false;
    if (c === 'vp9') return encoders['libvpx-vp9'] !== false;
    if (c === 'av1') return Boolean(encoders.libsvtav1);
    return false;
  };

  const addFiles = (list: FileList | null) => {
    if (!list || list.length === 0) return;
    const next: QueueItem[] = Array.from(list).map((file) => ({
      id: `${Date.now()}_${Math.random().toString(36).slice(2, 8)}`,
      file,
      status: 'pending',
      progress: {
        percent: 0,
        outTimeSec: 0,
        totalDurationSec: 0,
        speed: '-',
        fps: 0,
        outBytes: 0,
        etaSec: null,
      },
    }));
    setQueue((q) => [...q, ...next]);
    setEstimate(null);
  };

  const removeItem = (id: string) => {
    setQueue((q) => q.filter((x) => x.id !== id));
  };

  const saveProfile = () => {
    const name = profileName.trim();
    if (!name) return;
    const next: SavedProfile[] = [
      ...profiles.filter((p) => p.name !== name),
      {
        name,
        options: {
          presetId,
          codec,
          crf,
          speed,
          height,
          fps,
          audioMode,
          audioBitrate,
          targetMb,
          format,
          trimStart,
          trimEnd,
          deint,
          autocrop,
          lanczos,
          stripMeta,
        },
      },
    ];
    setProfiles(next);
    setProfileName('');
    try {
      localStorage.setItem(PROFILES_KEY, JSON.stringify(next));
    } catch {
      // ignore quota
    }
  };

  const applyProfile = (p: SavedProfile) => {
    const o = p.options;
    setPresetId(o.presetId);
    setCodec(o.codec);
    setCrf(o.crf);
    setSpeed(o.speed);
    setHeight(o.height);
    setFps(o.fps);
    setAudioMode(o.audioMode);
    setAudioBitrate(o.audioBitrate);
    setTargetMb(o.targetMb);
    setFormat(o.format);
    setTrimStart(o.trimStart);
    setTrimEnd(o.trimEnd);
    setDeint(o.deint);
    setAutocrop(o.autocrop);
    setLanczos(o.lanczos);
    setStripMeta(o.stripMeta);
  };

  const handleEstimate = async () => {
    const first = queue[0]?.file;
    if (!first) return;
    setEstBusy(true);
    setEstError(null);
    setEstimate(null);
    try {
      const fd = new FormData();
      fd.append('file', first);
      fd.append('codec', codec);
      fd.append('crf', String(crf));
      fd.append('speed', speed);
      fd.append('height', String(height));
      fd.append('fps', String(fps));
      fd.append('audioMode', audioMode);
      fd.append('audioBitrate', String(audioBitrate));
      fd.append('targetMb', String(targetMb));
      fd.append('lanczos', String(lanczos));
      const res = await fetch('/api/compress/estimate', { method: 'POST', body: fd });
      const data = await safeJson<any>(res, 'Estimate failed', fa);
      setEstimate(data);
    } catch (err) {
      setEstError((err as Error).message);
    } finally {
      setEstBusy(false);
    }
  };

  const runSingleQueueItem = (item: QueueItem, concurrency: number): Promise<void> => {
    return new Promise((resolve) => {
      void (async () => {
        setQueue((prev) =>
          prev.map((q) => (q.id === item.id ? { ...q, status: 'running', error: undefined, stage: 'Uploading...' } : q))
        );
        try {
          const fd = new FormData();
          fd.append('file', item.file);
          fd.append('codec', codec);
          fd.append('crf', String(crf));
          fd.append('speed', speed);
          fd.append('height', String(height));
          fd.append('fps', String(fps));
          fd.append('audioMode', audioMode);
          fd.append('audioBitrate', String(audioBitrate));
          fd.append('targetMb', String(targetMb));
          fd.append('format', format);
          fd.append('trimStart', trimStart);
          fd.append('trimEnd', trimEnd);
          fd.append('deint', String(deint));
          fd.append('autocrop', String(autocrop));
          fd.append('lanczos', String(lanczos));
          fd.append('stripMeta', String(stripMeta));
          fd.append('parallelJobs', String(concurrency));

          const res = await fetch('/api/compress/start', { method: 'POST', body: fd });
          const data = await safeJson<{ jobId?: string }>(res, 'Could not start job.', fa);
          if (!data.jobId) throw new Error('Could not start job.');

          setQueue((prev) => prev.map((q) => (q.id === item.id ? { ...q, jobId: data.jobId } : q)));

          subscribeJob<CompressResult>(data.jobId, (ev) => {
            setQueue((prev) =>
              prev.map((q) => {
                if (q.id !== item.id) return q;
                return {
                  ...q,
                  status: ev.status === 'queued' ? 'running' : ev.status,
                  stage: ev.stage,
                  progress: ev.progress ?? q.progress,
                  result: ev.result ?? q.result,
                  error: ev.error,
                };
              })
            );
            if (ev.status === 'done' && ev.result && !previewItem) {
              setPreviewItem(ev.result);
            }
            if (ev.status === 'done' || ev.status === 'error' || ev.status === 'cancelled') {
              resolve();
            }
          });
        } catch (err) {
          setQueue((prev) =>
            prev.map((q) => (q.id === item.id ? { ...q, status: 'error', error: (err as Error).message } : q))
          );
          resolve();
        }
      })();
    });
  };

  const handleStartBatch = async () => {
    const pending = queue.filter((q) => q.status === 'pending' || q.status === 'error' || q.status === 'cancelled');
    if (pending.length === 0 || !codecAvailable(codec)) return;

    setBatchRunning(true);
    const concurrency = Math.max(1, Math.min(serverCores, parallelJobs, pending.length));
    let cursor = 0;

    const worker = async () => {
      while (cursor < pending.length) {
        const idx = cursor++;
        await runSingleQueueItem(pending[idx], concurrency);
      }
    };

    await Promise.all(Array.from({ length: concurrency }, () => worker()));
    setBatchRunning(false);
  };

  const handleCancelAll = async () => {
    const active = queue.filter((q) => q.status === 'running' && q.jobId);
    await Promise.all(active.map((q) => cancelJob(q.jobId!)));
  };

  const totals = useMemo(() => {
    const done = queue.filter((q) => q.status === 'done' && q.result);
    const totalIn = done.reduce((acc, q) => acc + (q.result?.originalSize ?? 0), 0);
    const totalOut = done.reduce((acc, q) => acc + (q.result?.outputSize ?? 0), 0);
    const overallPct =
      queue.length === 0
        ? 0
        : queue.reduce((acc, q) => acc + (q.status === 'done' ? 100 : q.progress.percent), 0) / queue.length;
    return {
      doneCount: done.length,
      totalIn,
      totalOut,
      savedPct: totalIn > 0 ? Number((((totalIn - totalOut) / totalIn) * 100).toFixed(1)) : 0,
      overallPct: Number(overallPct.toFixed(1)),
    };
  }, [queue]);

  const cliCommand = useMemo(
    () =>
      buildCompressCliCommand({
        filename: queue[0]?.file.name ?? 'movie.mp4',
        preset: presetId,
        codec,
        crf,
        speed,
        height,
        fps,
        audioMode,
        audioBitrate,
        targetMb,
        format,
        trimStart,
        trimEnd,
        deint,
        autocrop,
        lanczos,
        stripMeta,
      }) + (parallelJobs > 1 ? ` -j ${parallelJobs}` : ''),
    [
      queue,
      presetId,
      codec,
      crf,
      speed,
      height,
      fps,
      audioMode,
      audioBitrate,
      targetMb,
      format,
      trimStart,
      trimEnd,
      deint,
      autocrop,
      lanczos,
      stripMeta,
      parallelJobs,
    ]
  );

  return (
    <div className="min-w-0 space-y-6">
      <div className="grid min-w-0 gap-6 xl:grid-cols-12">
        <div className="min-w-0 space-y-5 xl:col-span-8">
          {/* Multi-file Drop Zone & Parallel Queue */}
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <h2 className="text-sm font-semibold text-zinc-100">
                  {fa ? 'صف پردازش موازی (Batch Queue)' : 'Parallel Batch Queue'}
                </h2>
                <p className="text-xs text-zinc-500">
                  {fa
                    ? `${queue.length} فایل · ${totals.doneCount} تکمیل‌شده · ${serverCores} هسته فعال`
                    : `${queue.length} queued · ${totals.doneCount} completed · ${serverCores} server cores`}
                </p>
              </div>
              <div className="flex items-center gap-2">
                <input
                  ref={inputRef}
                  type="file"
                  multiple
                  accept="video/*,.mkv,.avi,.mov,.wmv,.flv,.ts,.m2ts,.webm,.3gp"
                  className="hidden"
                  onChange={(e) => {
                    addFiles(e.target.files);
                    e.target.value = '';
                  }}
                />
                <button
                  type="button"
                  onClick={() => inputRef.current?.click()}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs font-medium text-zinc-100 transition hover:border-emerald-500/60"
                >
                  <Plus className="h-3.5 w-3.5 text-emerald-400" />
                  {fa ? 'افزودن ویدیو' : 'Add Videos'}
                </button>
                {queue.length > 0 && !batchRunning && (
                  <button
                    type="button"
                    onClick={() => {
                      setQueue([]);
                      setPreviewItem(null);
                      setEstimate(null);
                    }}
                    className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-800 px-3 py-1.5 text-xs text-zinc-400 transition hover:text-red-300"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                    {fa ? 'پاک‌کردن' : 'Clear'}
                  </button>
                )}
              </div>
            </div>

            {queue.length === 0 ? (
              <div
                onDragOver={(e) => e.preventDefault()}
                onDrop={(e) => {
                  e.preventDefault();
                  addFiles(e.dataTransfer.files);
                }}
                onClick={() => inputRef.current?.click()}
                className="cursor-pointer rounded-xl border border-dashed border-zinc-700 bg-zinc-950/60 p-10 text-center transition hover:border-emerald-500/60"
              >
                <p className="text-sm font-medium text-zinc-200">
                  {fa
                    ? 'یک یا چند ویدیو را اینجا رها کنید تا هم‌زمان فشرده شوند'
                    : 'Drop one or multiple videos here for parallel compression'}
                </p>
                <p className="mt-1 text-xs text-zinc-500">
                  MP4, MKV, MOV, WebM, AVI, TS, FLV — {fa ? 'حداکثر ۲۵۰MB هر فایل' : 'up to 250 MB per file'}
                </p>
              </div>
            ) : (
              <div className="space-y-3">
                {batchRunning && (
                  <div className="space-y-1.5 rounded-lg border border-zinc-800 bg-zinc-950 p-3">
                    <div className="flex items-center justify-between text-xs">
                      <span className="text-zinc-300">
                        {fa ? 'پیشرفت کل صف' : 'Overall Batch Progress'}
                      </span>
                      <span className="font-mono font-semibold tabular-nums text-emerald-400">
                        {totals.overallPct.toFixed(1)}%
                      </span>
                    </div>
                    <div className="h-2 overflow-hidden rounded-full bg-zinc-800">
                      <div
                        className="h-full bg-emerald-500 transition-[width] duration-200"
                        style={{ width: `${totals.overallPct}%` }}
                      />
                    </div>
                  </div>
                )}

                <div className="divide-y divide-zinc-800 rounded-xl border border-zinc-800 bg-zinc-950/60">
                  {queue.map((item) => (
                    <div key={item.id} className="space-y-2 p-3.5">
                      <div className="flex items-center justify-between gap-3">
                        <div className="min-w-0">
                          <p className="truncate text-sm font-medium text-zinc-100">{item.file.name}</p>
                          <p className="font-mono text-xs tabular-nums text-zinc-500" dir="ltr">
                            {formatBytes(item.file.size)}
                            {item.result && (
                              <>
                                {' '}→ {formatBytes(item.result.outputSize)} (
                                {item.result.savedPercent >= 0
                                  ? `-${item.result.savedPercent}%`
                                  : `+${Math.abs(item.result.savedPercent)}%`}
                                , {item.result.elapsedSec}s)
                              </>
                            )}
                          </p>
                        </div>

                        <div className="flex shrink-0 items-center gap-2">
                          {item.status === 'done' && item.result && (
                            <>
                              {item.result.playableInBrowser && (
                                <button
                                  type="button"
                                  onClick={() => setPreviewItem(item.result!)}
                                  className="inline-flex items-center gap-1 rounded-lg border border-zinc-700 px-2.5 py-1 text-xs text-zinc-200 hover:border-emerald-500/50"
                                >
                                  <Play className="h-3 w-3" />
                                  {fa ? 'پخش' : 'Play'}
                                </button>
                              )}
                              <a
                                href={item.result.downloadUrl}
                                className="inline-flex items-center gap-1 rounded-lg bg-emerald-500 px-2.5 py-1 text-xs font-semibold text-zinc-950 hover:bg-emerald-400"
                              >
                                <Download className="h-3 w-3" />
                                {fa ? 'دانلود' : 'Save'}
                              </a>
                            </>
                          )}
                          {item.status === 'running' && item.jobId && (
                            <button
                              type="button"
                              onClick={() => void cancelJob(item.jobId!)}
                              className="rounded-lg border border-zinc-700 p-1.5 text-zinc-400 hover:border-red-500/50 hover:text-red-300"
                              aria-label="Cancel"
                            >
                              <X className="h-3.5 w-3.5" />
                            </button>
                          )}
                          {item.status !== 'running' && (
                            <button
                              type="button"
                              onClick={() => removeItem(item.id)}
                              className="rounded-lg p-1.5 text-zinc-500 hover:bg-zinc-800 hover:text-zinc-200"
                              aria-label="Remove"
                            >
                              <Trash2 className="h-3.5 w-3.5" />
                            </button>
                          )}
                        </div>
                      </div>

                      {item.status === 'running' && (
                        <div className="space-y-1">
                          <div className="flex flex-wrap items-center justify-between gap-2 text-[11px] font-mono tabular-nums text-zinc-400" dir="ltr">
                            <span className="truncate font-sans">{item.stage || 'Processing'}</span>
                            <span className="flex items-center gap-2.5">
                              {item.progress.speed !== '-' && <span>{item.progress.speed}</span>}
                              {item.progress.fps > 0 && <span>{item.progress.fps} fps</span>}
                              {item.progress.etaSec !== null && item.progress.etaSec > 0 && (
                                <span>ETA {item.progress.etaSec}s</span>
                              )}
                              <span className="font-semibold text-emerald-400">
                                {item.progress.percent.toFixed(1)}%
                              </span>
                            </span>
                          </div>
                          <div className="h-1.5 overflow-hidden rounded-full bg-zinc-800">
                            <div
                              className="h-full bg-emerald-500 transition-[width] duration-200"
                              style={{ width: `${item.progress.percent}%` }}
                            />
                          </div>
                        </div>
                      )}

                      {item.status === 'done' && (
                        <div className="flex items-center gap-1.5 text-xs text-emerald-400">
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          <span>{fa ? 'تکمیل شد' : 'Completed'}</span>
                        </div>
                      )}

                      {item.status === 'error' && (
                        <p className="text-xs text-red-400">{item.error}</p>
                      )}
                      {item.status === 'cancelled' && (
                        <p className="text-xs text-amber-400">{fa ? 'لغو شد' : 'Cancelled'}</p>
                      )}
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>

          {/* 12 Presets */}
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-3">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'پریست‌های فشرده‌سازی (vc.sh)' : 'Compression Presets'}
            </h2>
            <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
              {activePresets.map((p) => {
                const active = presetId === p.id;
                const avail = codecAvailable(p.codec);
                return (
                  <button
                    key={p.id}
                    type="button"
                    onClick={() => selectPreset(p.id)}
                    className={`rounded-lg border p-3 text-start transition ${
                      active
                        ? 'border-emerald-500 bg-emerald-500/10 text-zinc-100'
                        : 'border-zinc-800 bg-zinc-950/60 text-zinc-300 hover:border-zinc-600'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2 text-xs">
                      <span className="font-mono font-semibold text-emerald-400">{p.label}</span>
                      <span className="font-mono text-zinc-500">{avail ? p.codec : 'Termux'}</span>
                    </div>
                    <p className="mt-1 text-xs leading-relaxed text-zinc-400">{p.description}</p>
                  </button>
                );
              })}
            </div>
          </div>

          {/* Fine-tune */}
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5">
            <button
              type="button"
              onClick={() => setShowAdvanced((v) => !v)}
              className="flex w-full items-center justify-between text-sm font-semibold text-zinc-100"
            >
              <span className="flex items-center gap-2">
                <SlidersHorizontal className="h-4 w-4 text-emerald-400" />
                {fa ? 'تنظیمات پیشرفته (کدک، CRF، برش، پروفایل‌ها)' : 'Advanced Settings & Profiles'}
              </span>
              <span className="text-xs text-zinc-400">
                {showAdvanced ? (fa ? 'بستن' : 'Hide') : fa ? 'باز کردن' : 'Expand'}
              </span>
            </button>

            {showAdvanced && (
              <div className="mt-4 space-y-5">
                <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'کدک' : 'Codec'}</span>
                    <select
                      value={codec}
                      onChange={(e) => setCodec(e.target.value as CodecId)}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                    >
                      {(Object.keys(CODEC_LABELS) as CodecId[]).map((c) => (
                        <option key={c} value={c}>
                          {CODEC_LABELS[c]} {codecAvailable(c) ? '' : '(Termux CLI)'}
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'فرمت خروجی' : 'Container'}</span>
                    <select
                      value={format}
                      onChange={(e) => setFormat(e.target.value as ContainerId)}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                    >
                      {CONTAINERS.map((c) => (
                        <option key={c} value={c}>.{c}</option>
                      ))}
                    </select>
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'سرعت انکودر' : 'Speed'}</span>
                    <select
                      value={speed}
                      onChange={(e) => setSpeed(e.target.value as SpeedId)}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                    >
                      {SPEEDS.map((s) => (
                        <option key={s} value={s}>{s}</option>
                      ))}
                    </select>
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="flex justify-between text-zinc-400">
                      <span>CRF</span>
                      <span className="font-mono tabular-nums text-emerald-400">{crf}</span>
                    </span>
                    <input
                      type="range"
                      min={16}
                      max={42}
                      value={crf}
                      onChange={(e) => setCrf(Number(e.target.value))}
                      className="w-full accent-emerald-500"
                    />
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'حداکثر ضلع کوتاه' : 'Max Short Side'}</span>
                    <select
                      value={height}
                      onChange={(e) => setHeight(Number(e.target.value))}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                    >
                      <option value={0}>{fa ? 'اصلی' : 'Original'}</option>
                      <option value={1080}>1080p</option>
                      <option value={720}>720p</option>
                      <option value={480}>480p</option>
                      <option value={360}>360p</option>
                    </select>
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">FPS</span>
                    <select
                      value={fps}
                      onChange={(e) => setFps(Number(e.target.value))}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                    >
                      <option value={0}>{fa ? 'اصلی' : 'Keep'}</option>
                      <option value={60}>60</option>
                      <option value={30}>30</option>
                      <option value={25}>25</option>
                      <option value={24}>24</option>
                    </select>
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'صدا' : 'Audio'}</span>
                    <select
                      value={audioMode}
                      onChange={(e) => setAudioMode(e.target.value as 'bitrate' | 'copy' | 'none')}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                    >
                      <option value="bitrate">{fa ? 'تنظیم بیت‌ریت' : 'Re-encode'}</option>
                      <option value="copy">{fa ? 'کپی' : 'Copy'}</option>
                      <option value="none">{fa ? 'بدون صدا' : 'Remove'}</option>
                    </select>
                  </label>
                  {audioMode === 'bitrate' && (
                    <label className="space-y-1 text-xs">
                      <span className="text-zinc-400">{fa ? 'بیت‌ریت صدا' : 'Audio Bitrate'}</span>
                      <select
                        value={audioBitrate}
                        onChange={(e) => setAudioBitrate(Number(e.target.value))}
                        className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                      >
                        <option value={48}>48 kbps</option>
                        <option value={64}>64 kbps</option>
                        <option value={96}>96 kbps</option>
                        <option value={128}>128 kbps</option>
                        <option value={192}>192 kbps</option>
                      </select>
                    </label>
                  )}
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'حجم هدف (MB)' : 'Target MB'}</span>
                    <input
                      type="number"
                      min={0}
                      max={2000}
                      value={targetMb}
                      onChange={(e) => setTargetMb(Math.max(0, Number(e.target.value) || 0))}
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-sm text-zinc-100"
                    />
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'شروع برش' : 'Trim Start'}</span>
                    <input
                      value={trimStart}
                      onChange={(e) => setTrimStart(e.target.value)}
                      placeholder="0:10"
                      dir="ltr"
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-sm text-zinc-100"
                    />
                  </label>
                  <label className="space-y-1 text-xs">
                    <span className="text-zinc-400">{fa ? 'پایان برش' : 'Trim End'}</span>
                    <input
                      value={trimEnd}
                      onChange={(e) => setTrimEnd(e.target.value)}
                      placeholder="1:30"
                      dir="ltr"
                      className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-sm text-zinc-100"
                    />
                  </label>
                </div>

                <div className="flex flex-wrap items-center gap-5 text-xs text-zinc-300">
                  <label className="flex items-center gap-2">
                    <input type="checkbox" checked={deint} onChange={(e) => setDeint(e.target.checked)} className="accent-emerald-500" />
                    {fa ? 'دی‌اینترلیس' : 'Deinterlace'}
                  </label>
                  <label className="flex items-center gap-2">
                    <input type="checkbox" checked={autocrop} onChange={(e) => setAutocrop(e.target.checked)} className="accent-emerald-500" />
                    {fa ? 'حذف نوار سیاه' : 'Auto-crop'}
                  </label>
                  <label className="flex items-center gap-2">
                    <input type="checkbox" checked={lanczos} onChange={(e) => setLanczos(e.target.checked)} className="accent-emerald-500" />
                    Lanczos
                  </label>
                  <label className="flex items-center gap-2">
                    <input type="checkbox" checked={stripMeta} onChange={(e) => setStripMeta(e.target.checked)} className="accent-emerald-500" />
                    {fa ? 'حذف متادیتا' : 'Strip metadata'}
                  </label>
                </div>

                {/* Saved Profiles */}
                <div className="border-t border-zinc-800 pt-4 space-y-2.5">
                  <p className="text-xs font-medium text-zinc-300">
                    {fa ? 'پروفایل‌های ذخیره‌شده (مرورگر)' : 'Saved Profiles'}
                  </p>
                  <div className="flex flex-wrap gap-2">
                    <input
                      value={profileName}
                      onChange={(e) => setProfileName(e.target.value)}
                      placeholder={fa ? 'نام پروفایل...' : 'Profile name...'}
                      className="rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-100"
                    />
                    <button
                      type="button"
                      onClick={saveProfile}
                      className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-200 hover:border-emerald-500/50"
                    >
                      <Save className="h-3.5 w-3.5 text-emerald-400" />
                      {fa ? 'ذخیره' : 'Save'}
                    </button>
                  </div>
                  {profiles.length > 0 && (
                    <div className="flex flex-wrap gap-2">
                      {profiles.map((p) => (
                        <div key={p.name} className="inline-flex items-center rounded-lg border border-zinc-800 bg-zinc-950">
                          <button
                            type="button"
                            onClick={() => applyProfile(p)}
                            className="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs text-zinc-300 hover:text-emerald-300"
                          >
                            <FolderOpen className="h-3 w-3" />
                            {p.name}
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              const next = profiles.filter((x) => x.name !== p.name);
                              setProfiles(next);
                              localStorage.setItem(PROFILES_KEY, JSON.stringify(next));
                            }}
                            className="px-1.5 text-zinc-600 hover:text-red-400"
                          >
                            <X className="h-3 w-3" />
                          </button>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            )}
          </div>
        </div>

        {/* Right Control Column */}
        <div className="min-w-0 space-y-4 xl:col-span-4">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'تنظیمات اجرا و سرعت' : 'Execution & Parallelism'}
            </h2>

            <label className="block space-y-1.5 text-xs">
              <span className="flex justify-between text-zinc-400">
                <span>{fa ? 'تعداد کار هم‌زمان (-j)' : 'Parallel Workers (-j)'}</span>
                <span className="font-mono tabular-nums text-emerald-400">
                  {parallelJobs} / {serverCores}
                </span>
              </span>
              <input
                type="range"
                min={1}
                max={serverCores}
                value={parallelJobs}
                onChange={(e) => setParallelJobs(Number(e.target.value))}
                className="w-full accent-emerald-500"
              />
            </label>

            <dl className="space-y-1.5 border-t border-zinc-800 pt-3 text-xs">
              <div className="flex justify-between">
                <dt className="text-zinc-400">{fa ? 'پریست' : 'Preset'}</dt>
                <dd className="font-mono text-emerald-400">{presetId}</dd>
              </div>
              <div className="flex justify-between">
                <dt className="text-zinc-400">{fa ? 'کدک / فرمت' : 'Codec / Container'}</dt>
                <dd className="font-mono text-zinc-200">{codec} → .{format}</dd>
              </div>
              <div className="flex justify-between">
                <dt className="text-zinc-400">{fa ? 'کیفیت' : 'Quality'}</dt>
                <dd className="font-mono tabular-nums text-zinc-200">
                  {targetMb > 0 ? `~${targetMb} MB` : `CRF ${crf}`}
                </dd>
              </div>
              {totals.doneCount > 0 && (
                <div className="flex justify-between border-t border-zinc-800 pt-1.5">
                  <dt className="text-zinc-400">{fa ? 'کل صرفه‌جویی' : 'Total Saved'}</dt>
                  <dd className="font-mono tabular-nums text-emerald-400">
                    -{totals.savedPct}% ({formatBytes(totals.totalIn - totals.totalOut)})
                  </dd>
                </div>
              )}
            </dl>

            <div className="flex gap-2">
              <button
                type="button"
                disabled={queue.length === 0 || estBusy || !codecAvailable(codec)}
                onClick={handleEstimate}
                className="flex-1 inline-flex items-center justify-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-xs font-medium text-zinc-200 transition hover:border-emerald-500/50 disabled:opacity-40"
              >
                {estBusy ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Gauge className="h-3.5 w-3.5 text-emerald-400" />}
                {fa ? 'تخمین حجم' : 'Estimate Size'}
              </button>
            </div>

            {estimate && (
              <div className="rounded-lg border border-zinc-800 bg-zinc-950 p-3 text-xs space-y-1 font-mono tabular-nums" dir="ltr">
                <div className="flex justify-between">
                  <span className="text-zinc-500">Est. size</span>
                  <span className="text-emerald-400">
                    {formatBytes(estimate.estimatedBytes)} (-{estimate.savedPercent}%)
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-500">Est. time</span>
                  <span className="text-zinc-200">
                    ~{estimate.estimatedTimeSec}s ({estimate.speedX}x)
                  </span>
                </div>
              </div>
            )}
            {estError && <p className="text-xs text-red-400">{estError}</p>}

            {!codecAvailable(codec) && (
              <div className="flex items-start gap-2 rounded-lg border border-amber-500/30 bg-amber-500/10 p-3 text-xs text-amber-300">
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
                <span>
                  {fa
                    ? `کدک ${codec} در این سرور موجود نیست. x264 / x265 / vp9 را انتخاب کنید.`
                    : `Codec "${codec}" is unavailable here. Choose x264, x265, or vp9.`}
                </span>
              </div>
            )}

            <div className="flex gap-2">
              <button
                type="button"
                disabled={queue.filter((q) => q.status !== 'done').length === 0 || batchRunning || !codecAvailable(codec)}
                onClick={handleStartBatch}
                className="flex-1 rounded-lg bg-emerald-500 px-4 py-2.5 text-sm font-semibold text-zinc-950 transition hover:bg-emerald-400 disabled:cursor-not-allowed disabled:opacity-40"
              >
                {batchRunning
                  ? fa
                    ? 'در حال فشرده‌سازی...'
                    : 'Running Batch...'
                  : fa
                  ? 'شروع فشرده‌سازی صف'
                  : 'Start Batch'}
              </button>
              {batchRunning && (
                <button
                  type="button"
                  onClick={() => void handleCancelAll()}
                  className="rounded-lg border border-red-500/40 bg-red-500/10 px-3 py-2.5 text-xs font-medium text-red-300 hover:bg-red-500/20"
                >
                  {fa ? 'لغو' : 'Stop'}
                </button>
              )}
            </div>
          </div>

          <CommandBox
            title={fa ? 'معادل دستور Termux' : 'Equivalent Termux CLI'}
            command={cliCommand}
          />
        </div>
      </div>

      {/* Results & Compare Table */}
      {totals.doneCount > 0 && (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
          <h3 className="text-sm font-semibold text-zinc-100">
            {fa ? 'نتایج و مقایسه حجم' : 'Results & Comparison'}
          </h3>
          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead className="border-b border-zinc-800 text-zinc-500">
                <tr>
                  <th className="py-2 text-start font-medium">{fa ? 'فایل' : 'File'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'اصلی' : 'Before'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'خروجی' : 'After'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'کاهش' : 'Saved'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'زمان' : 'Time'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'دریافت' : 'Action'}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-zinc-800/70 font-mono tabular-nums">
                {queue
                  .filter((q) => q.status === 'done' && q.result)
                  .map((q) => {
                    const r = q.result!;
                    return (
                      <tr key={q.id} className="hover:bg-zinc-950/50">
                        <td className="max-w-[240px] truncate py-2.5 font-sans text-zinc-200">{r.filename}</td>
                        <td className="py-2.5 text-end text-zinc-400" dir="ltr">{formatBytes(r.originalSize)}</td>
                        <td className="py-2.5 text-end text-emerald-400" dir="ltr">{formatBytes(r.outputSize)}</td>
                        <td className="py-2.5 text-end text-zinc-200" dir="ltr">
                          {r.savedPercent >= 0 ? `-${r.savedPercent}%` : `+${Math.abs(r.savedPercent)}%`}
                        </td>
                        <td className="py-2.5 text-end text-zinc-400" dir="ltr">
                          {r.elapsedSec}s · {formatDuration(r.output.duration)}
                        </td>
                        <td className="py-2.5 text-end">
                          <a href={r.downloadUrl} className="font-sans text-emerald-400 hover:underline">
                            {fa ? 'دانلود' : 'Download'}
                          </a>
                        </td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          </div>

          {previewItem && previewItem.playableInBrowser && (
            <div className="space-y-2 border-t border-zinc-800 pt-4">
              <p className="text-xs text-zinc-400">{previewItem.filename}</p>
              <video
                controls
                src={previewItem.url}
                className="max-h-96 w-full rounded-lg border border-zinc-800 bg-black"
              />
            </div>
          )}
        </div>
      )}
    </div>
  );
};
