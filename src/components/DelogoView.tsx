import React, { useMemo, useRef, useState } from 'react';
import { Eraser, Download, Trash2, AlertCircle, Image as ImageIcon } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import { safeJson } from '../lib/api';
import { useSingleJob } from '../hooks/useJobProgress';
import { DropZone } from './DropZone';
import { ProgressBar } from './ProgressBar';
import { CommandBox } from './CommandBox';

interface LogoBox {
  id: string;
  x: number;
  y: number;
  w: number;
  h: number;
  start: string;
  end: string;
}

interface DelogoResult {
  filename: string;
  sizeBytes: number;
  url: string;
  downloadUrl: string;
}

export const DelogoView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [file, setFile] = useState<File | null>(null);
  const [frameUrl, setFrameUrl] = useState<string | null>(null);
  const [videoSize, setVideoSize] = useState<{ w: number; h: number; dur: number }>({ w: 0, h: 0, dur: 0 });
  const [frameAt, setFrameAt] = useState<number>(1);
  const [loadingFrame, setLoadingFrame] = useState(false);
  const [boxes, setBoxes] = useState<LogoBox[]>([]);
  const [dragStart, setDragStart] = useState<{ x: number; y: number } | null>(null);
  const [draftBox, setDraftBox] = useState<{ x: number; y: number; w: number; h: number } | null>(null);
  const imgRef = useRef<HTMLImageElement>(null);
  const job = useSingleJob<DelogoResult>();

  const loadPreviewFrame = async (targetFile: File, atSec: number) => {
    setLoadingFrame(true);
    job.setError(null);
    try {
      const fd = new FormData();
      fd.append('file', targetFile);
      fd.append('atSec', String(atSec));
      const res = await fetch('/api/preview-frame', { method: 'POST', body: fd });
      const data = await safeJson<{ url: string; width: number; height: number; duration: number; atSec: number }>(res, 'Preview failed', fa);
      setFrameUrl(data.url);
      setVideoSize({ w: data.width, h: data.height, dur: data.duration });
      setFrameAt(Number(data.atSec.toFixed(1)));
    } catch (err) {
      job.setError((err as Error).message);
    } finally {
      setLoadingFrame(false);
    }
  };

  const toVideoCoords = (e: React.PointerEvent<HTMLDivElement>) => {
    const img = imgRef.current;
    if (!img || !videoSize.w || !videoSize.h) return null;
    const rect = img.getBoundingClientRect();
    const relX = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width));
    const relY = Math.max(0, Math.min(1, (e.clientY - rect.top) / rect.height));
    return { x: Math.round(relX * videoSize.w), y: Math.round(relY * videoSize.h) };
  };

  const onPointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    const p = toVideoCoords(e);
    if (!p) return;
    setDragStart(p);
    setDraftBox({ x: p.x, y: p.y, w: 0, h: 0 });
  };

  const onPointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!dragStart) return;
    const p = toVideoCoords(e);
    if (!p) return;
    setDraftBox({
      x: Math.min(dragStart.x, p.x),
      y: Math.min(dragStart.y, p.y),
      w: Math.abs(p.x - dragStart.x),
      h: Math.abs(p.y - dragStart.y),
    });
  };

  const onPointerUp = () => {
    if (draftBox && draftBox.w >= 12 && draftBox.h >= 12) {
      setBoxes((prev) => [
        ...prev,
        {
          id: `${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
          ...draftBox,
          start: '',
          end: '',
        },
      ]);
    }
    setDragStart(null);
    setDraftBox(null);
  };

  const handleRun = async () => {
    if (!file || boxes.length === 0) return;
    job.reset();
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append(
        'boxes',
        JSON.stringify(
          boxes.map((b) => ({
            x: b.x,
            y: b.y,
            w: b.w,
            h: b.h,
            start: b.start.trim() !== '' ? Number(b.start) : null,
            end: b.end.trim() !== '' ? Number(b.end) : null,
          }))
        )
      );
      const res = await fetch('/api/delogo/start', { method: 'POST', body: fd });
      const data = await safeJson<{ jobId: string }>(res, 'Delogo failed', fa);
      job.watch(data.jobId);
    } catch (err) {
      job.setError((err as Error).message);
    }
  };

  const cliCommand = useMemo(() => {
    const fname = `"${(file?.name ?? 'clip.mp4').replace(/["\\]/g, '')}"`;
    const boxArgs = boxes
      .map((b) => {
        const span = b.start.trim() && b.end.trim() ? `@${b.start.trim()}-${b.end.trim()}` : '';
        return `--logo-box ${b.x}:${b.y}:${b.w}:${b.h}${span}`;
      })
      .join(' ');
    return `vc --delogo -y ${boxArgs || '--logo-mode moving'} ${fname}`;
  }, [file, boxes]);

  return (
    <div className="min-w-0 space-y-6">
      <div className="grid min-w-0 gap-6 xl:grid-cols-12">
        <div className="min-w-0 space-y-5 xl:col-span-8">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'حذف لوگو و واترمارک (انتخاب مستقیم روی تصویر)' : 'Logo & Watermark Remover'}
            </h2>
            <DropZone
              file={file}
              onFileChange={(f) => {
                setFile(f);
                setFrameUrl(null);
                setBoxes([]);
                job.reset();
                if (f) void loadPreviewFrame(f, 1);
              }}
              label={fa ? 'ویدیو را انتخاب کنید تا فریم پیش‌نمایش ساخته شود' : 'Drop a video to extract an interactive preview frame'}
              compact
            />

            {file && videoSize.dur > 0 && (
              <div className="flex flex-wrap items-center gap-3 text-xs">
                <span className="text-zinc-400">{fa ? 'زمان فریم پیش‌نمایش:' : 'Preview frame at:'}</span>
                <input
                  type="range"
                  min={0}
                  max={Math.max(1, videoSize.dur - 0.1)}
                  step={0.5}
                  value={frameAt}
                  onChange={(e) => setFrameAt(Number(e.target.value))}
                  className="w-44 accent-emerald-500"
                />
                <span className="font-mono tabular-nums text-zinc-200">{frameAt.toFixed(1)}s</span>
                <button
                  type="button"
                  disabled={loadingFrame}
                  onClick={() => void loadPreviewFrame(file, frameAt)}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-200 hover:border-emerald-500/50"
                >
                  <ImageIcon className="h-3.5 w-3.5 text-emerald-400" />
                  {loadingFrame ? (fa ? 'در حال بارگذاری...' : 'Loading...') : fa ? 'بارگذاری فریم' : 'Load Frame'}
                </button>
              </div>
            )}

            {frameUrl && videoSize.w > 0 && (
              <div className="space-y-2">
                <p className="text-xs text-zinc-400">
                  {fa
                    ? 'با ماوس روی محل لوگو بکشید تا کادر حذف رسم شود (می‌توانید چند لوگو بکشید).'
                    : 'Click and drag directly over each logo on the frame to draw removal regions.'}
                </p>
                <div
                  className="relative select-none overflow-hidden rounded-lg border border-zinc-700 bg-black cursor-crosshair"
                  onPointerDown={onPointerDown}
                  onPointerMove={onPointerMove}
                  onPointerUp={onPointerUp}
                  onPointerLeave={onPointerUp}
                >
                  <img
                    ref={imgRef}
                    src={frameUrl}
                    alt="Preview frame"
                    draggable={false}
                    className="block w-full h-auto"
                  />
                  {boxes.map((b, i) => (
                    <div
                      key={b.id}
                      style={{
                        left: `${(b.x / videoSize.w) * 100}%`,
                        top: `${(b.y / videoSize.h) * 100}%`,
                        width: `${(b.w / videoSize.w) * 100}%`,
                        height: `${(b.h / videoSize.h) * 100}%`,
                      }}
                      className="pointer-events-none absolute border-2 border-red-500 bg-red-500/20"
                    >
                      <span className="absolute -top-5 left-0 bg-red-600 px-1.5 py-0.5 font-mono text-[10px] font-bold text-white">
                        #{i + 1}
                      </span>
                    </div>
                  ))}
                  {draftBox && (
                    <div
                      style={{
                        left: `${(draftBox.x / videoSize.w) * 100}%`,
                        top: `${(draftBox.y / videoSize.h) * 100}%`,
                        width: `${(draftBox.w / videoSize.w) * 100}%`,
                        height: `${(draftBox.h / videoSize.h) * 100}%`,
                      }}
                      className="pointer-events-none absolute border-2 border-dashed border-emerald-400 bg-emerald-400/20"
                    />
                  )}
                </div>
              </div>
            )}
          </div>
        </div>

        <div className="min-w-0 space-y-4 xl:col-span-4">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h3 className="text-sm font-semibold text-zinc-100">
              {fa ? `کادرهای انتخاب‌شده (${boxes.length})` : `Logo Regions (${boxes.length})`}
            </h3>

            {boxes.length === 0 ? (
              <p className="text-xs text-zinc-500">
                {fa ? 'هنوز کادری رسم نشده است.' : 'No regions drawn yet.'}
              </p>
            ) : (
              <div className="space-y-2.5">
                {boxes.map((b, i) => (
                  <div key={b.id} className="space-y-2 rounded-lg border border-zinc-800 bg-zinc-950 p-3 text-xs">
                    <div className="flex items-center justify-between">
                      <span className="font-mono font-semibold text-red-400" dir="ltr">
                        #{i + 1} · {b.x}:{b.y}:{b.w}:{b.h}
                      </span>
                      <button
                        type="button"
                        onClick={() => setBoxes((prev) => prev.filter((x) => x.id !== b.id))}
                        className="text-zinc-500 hover:text-red-400"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                    <div className="grid grid-cols-2 gap-2">
                      <input
                        placeholder={fa ? 'شروع (ثانیه)' : 'Start s'}
                        value={b.start}
                        dir="ltr"
                        onChange={(e) =>
                          setBoxes((prev) =>
                            prev.map((x) => (x.id === b.id ? { ...x, start: e.target.value } : x))
                          )
                        }
                        className="rounded border border-zinc-800 bg-zinc-900 px-2 py-1 font-mono text-[11px]"
                      />
                      <input
                        placeholder={fa ? 'پایان (ثانیه)' : 'End s'}
                        value={b.end}
                        dir="ltr"
                        onChange={(e) =>
                          setBoxes((prev) =>
                            prev.map((x) => (x.id === b.id ? { ...x, end: e.target.value } : x))
                          )
                        }
                        className="rounded border border-zinc-800 bg-zinc-900 px-2 py-1 font-mono text-[11px]"
                      />
                    </div>
                  </div>
                ))}
              </div>
            )}

            <button
              type="button"
              disabled={!file || boxes.length === 0 || job.busy}
              onClick={handleRun}
              className="flex w-full items-center justify-center gap-2 rounded-lg bg-emerald-500 px-4 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
            >
              <Eraser className="h-4 w-4" />
              {fa ? 'حذف لوگو با FFmpeg' : 'Remove Logo(s)'}
            </button>

            {job.busy && (
              <ProgressBar
                lang={lang}
                percent={job.progress.percent}
                stage={job.stage}
                progress={job.progress}
                onCancel={() => void job.cancel()}
              />
            )}

            {job.error && (
              <div className="flex items-start gap-2 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-300">
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>{job.error}</span>
              </div>
            )}
          </div>

          <CommandBox
            title={fa ? 'دستور Termux (با تشخیص خودکار)' : 'Termux CLI (auto-detect)'}
            command={cliCommand}
          />
        </div>
      </div>

      {job.result && (
        <div className="rounded-xl border border-emerald-500/30 bg-zinc-900/80 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-emerald-400">
                {fa ? 'لوگو با موفقیت حذف شد' : 'Logo Removal Complete'}
              </h3>
              <p className="text-xs text-zinc-400 font-mono" dir="ltr">
                {job.result.filename} · {formatBytes(job.result.sizeBytes)}
              </p>
            </div>
            <a
              href={job.result.downloadUrl}
              className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-4 py-2 text-xs font-semibold text-zinc-950 hover:bg-emerald-400"
            >
              <Download className="h-4 w-4" />
              {fa ? 'دانلود خروجی' : 'Download'}
            </a>
          </div>
          <video controls src={job.result.url} className="max-h-96 w-full rounded-lg border border-zinc-800 bg-black" />
        </div>
      )}
    </div>
  );
};
