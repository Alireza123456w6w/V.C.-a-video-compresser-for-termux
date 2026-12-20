import React, { useMemo, useRef, useState } from 'react';
import { Focus, Download, AlertCircle } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import { safeJson } from '../lib/api';
import { useSingleJob } from '../hooks/useJobProgress';
import { DropZone } from './DropZone';
import { ProgressBar } from './ProgressBar';
import { CommandBox } from './CommandBox';

interface Point {
  x: number;
  y: number;
}

interface StabResult {
  filename: string;
  sizeBytes: number;
  url: string;
  downloadUrl: string;
}

export const StabilizeView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [file, setFile] = useState<File | null>(null);
  const [mode, setMode] = useState<'global' | 'perspective'>('global');
  const [smoothing, setSmoothing] = useState<number>(15);
  const [shakiness, setShakiness] = useState<number>(6);
  const [frameUrl, setFrameUrl] = useState<string | null>(null);
  const [videoSize, setVideoSize] = useState<{ w: number; h: number }>({ w: 0, h: 0 });
  const [corners, setCorners] = useState<Point[]>([]);
  const [draggingIdx, setDraggingIdx] = useState<number | null>(null);
  const imgRef = useRef<HTMLImageElement>(null);
  const job = useSingleJob<StabResult>();

  const loadFrame = async (target: File) => {
    try {
      const fd = new FormData();
      fd.append('file', target);
      fd.append('atSec', '1');
      const res = await fetch('/api/preview-frame', { method: 'POST', body: fd });
      const data = await safeJson<{ url: string; width: number; height: number }>(res, 'Frame failed', fa);
      setFrameUrl(data.url);
      setVideoSize({ w: data.width, h: data.height });
      // Initial inset rectangle (TL, TR, BL, BR) matching FFmpeg perspective filter order
      setCorners([
        { x: Math.round(data.width * 0.15), y: Math.round(data.height * 0.15) },
        { x: Math.round(data.width * 0.85), y: Math.round(data.height * 0.15) },
        { x: Math.round(data.width * 0.15), y: Math.round(data.height * 0.85) },
        { x: Math.round(data.width * 0.85), y: Math.round(data.height * 0.85) },
      ]);
    } catch (err) {
      job.setError((err as Error).message);
    }
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (draggingIdx === null || !imgRef.current || !videoSize.w) return;
    const rect = imgRef.current.getBoundingClientRect();
    const x = Math.round(Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width)) * videoSize.w);
    const y = Math.round(Math.max(0, Math.min(1, (e.clientY - rect.top) / rect.height)) * videoSize.h);
    setCorners((prev) => prev.map((c, idx) => (idx === draggingIdx ? { x, y } : c)));
  };

  const handleRun = async () => {
    if (!file) return;
    job.reset();
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('mode', mode);
      fd.append('smoothing', String(smoothing));
      fd.append('shakiness', String(shakiness));
      if (mode === 'perspective') fd.append('corners', JSON.stringify(corners));
      const res = await fetch('/api/stabilize/start', { method: 'POST', body: fd });
      const data = await safeJson<{ jobId: string }>(res, 'Stabilize failed', fa);
      job.watch(data.jobId);
    } catch (err) {
      job.setError((err as Error).message);
    }
  };

  const cliCommand = useMemo(() => {
    const f = `"${(file?.name ?? 'clip.mp4').replace(/["\\]/g, '')}"`;
    if (mode === 'global') return `vc --frame-stab global ${f}`;
    const cStr = corners.map((c) => `${c.x},${c.y}`).join(' ');
    return `vc --frame-stab crop --frame-corners "${cStr}" ${f}`;
  }, [file, mode, corners]);

  const cornerLabels = ['TL', 'TR', 'BL', 'BR'];

  return (
    <div className="min-w-0 space-y-6">
      <div className="grid min-w-0 gap-6 xl:grid-cols-12">
        <div className="min-w-0 space-y-5 xl:col-span-8">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'تثبیت تصویر و صاف‌کردن قاب (Frame Stabilizer)' : 'Frame Stabilizer & Perspective Crop'}
            </h2>
            <DropZone
              file={file}
              onFileChange={(f) => {
                setFile(f);
                setFrameUrl(null);
                setCorners([]);
                job.reset();
                if (f && mode === 'perspective') void loadFrame(f);
              }}
              label={fa ? 'ویدیو را انتخاب کنید' : 'Drop a shaky video or angled screen recording'}
              compact
            />

            <div className="flex flex-wrap gap-2">
              <button
                type="button"
                onClick={() => setMode('global')}
                className={`rounded-lg border px-4 py-2 text-xs font-medium transition ${
                  mode === 'global'
                    ? 'border-emerald-500 bg-emerald-500/10 text-emerald-300'
                    : 'border-zinc-700 bg-zinc-950 text-zinc-400'
                }`}
              >
                {fa ? 'تثبیت کل تصویر (vidstab 2-pass)' : 'Global Stabilize (vidstab)'}
              </button>
              <button
                type="button"
                onClick={() => {
                  setMode('perspective');
                  if (file && !frameUrl) void loadFrame(file);
                }}
                className={`rounded-lg border px-4 py-2 text-xs font-medium transition ${
                  mode === 'perspective'
                    ? 'border-emerald-500 bg-emerald-500/10 text-emerald-300'
                    : 'border-zinc-700 bg-zinc-950 text-zinc-400'
                }`}
              >
                {fa ? 'صاف‌کردن قاب ۴ گوشه (Perspective Crop)' : '4-Corner Perspective Crop'}
              </button>
            </div>

            {mode === 'global' && (
              <div className="grid gap-4 sm:grid-cols-2 text-xs">
                <label className="space-y-1">
                  <span className="flex justify-between text-zinc-400">
                    <span>{fa ? 'نرمی حرکت (Smoothing)' : 'Smoothing'}</span>
                    <span className="font-mono text-emerald-400">{smoothing}</span>
                  </span>
                  <input type="range" min={1} max={50} value={smoothing} onChange={(e) => setSmoothing(Number(e.target.value))} className="w-full accent-emerald-500" />
                </label>
                <label className="space-y-1">
                  <span className="flex justify-between text-zinc-400">
                    <span>{fa ? 'شدت لرزش (Shakiness)' : 'Shakiness'}</span>
                    <span className="font-mono text-emerald-400">{shakiness}</span>
                  </span>
                  <input type="range" min={1} max={10} value={shakiness} onChange={(e) => setShakiness(Number(e.target.value))} className="w-full accent-emerald-500" />
                </label>
              </div>
            )}

            {mode === 'perspective' && frameUrl && corners.length === 4 && (
              <div className="space-y-2">
                <p className="text-xs text-zinc-400">
                  {fa
                    ? 'چهار گوشه (TL, TR, BL, BR) را روی گوشه‌های صفحه نمایش یا کاغذ بکشید.'
                    : 'Drag the 4 corner pins (TL, TR, BL, BR) onto the corners of the screen or sheet.'}
                </p>
                <div
                  className="relative select-none overflow-hidden rounded-lg border border-zinc-700 bg-black"
                  onPointerMove={handlePointerMove}
                  onPointerUp={() => setDraggingIdx(null)}
                  onPointerLeave={() => setDraggingIdx(null)}
                >
                  <img ref={imgRef} src={frameUrl} alt="Frame" draggable={false} className="block w-full h-auto" />
                  <svg className="pointer-events-none absolute inset-0 h-full w-full" viewBox={`0 0 ${videoSize.w} ${videoSize.h}`} preserveAspectRatio="none">
                    <polygon
                      points={`${corners[0].x},${corners[0].y} ${corners[1].x},${corners[1].y} ${corners[3].x},${corners[3].y} ${corners[2].x},${corners[2].y}`}
                      fill="rgba(16,185,129,0.16)"
                      stroke="#10b981"
                      strokeWidth={Math.max(2, videoSize.w / 320)}
                    />
                  </svg>
                  {corners.map((c, idx) => (
                    <button
                      key={cornerLabels[idx]}
                      type="button"
                      onPointerDown={() => setDraggingIdx(idx)}
                      style={{
                        left: `${(c.x / videoSize.w) * 100}%`,
                        top: `${(c.y / videoSize.h) * 100}%`,
                      }}
                      className="absolute -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-zinc-950 bg-emerald-400 px-1.5 py-0.5 font-mono text-[10px] font-bold text-zinc-950 shadow cursor-grab active:cursor-grabbing"
                    >
                      {cornerLabels[idx]}
                    </button>
                  ))}
                </div>
              </div>
            )}

            <button
              type="button"
              disabled={!file || job.busy || (mode === 'perspective' && corners.length !== 4)}
              onClick={handleRun}
              className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-5 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
            >
              <Focus className="h-4 w-4" />
              {fa ? 'شروع تثبیت / برش' : 'Run Stabilizer'}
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
        </div>

        <div className="min-w-0 space-y-4 xl:col-span-4">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/40 p-5 text-xs text-zinc-400 space-y-2">
            <p className="font-semibold text-zinc-200">{fa ? 'حالت‌های پیشرفته Termux' : 'Tracking Modes'}</p>
            <p>
              {fa
                ? 'در این نسخه وب، تثبیت ۲ مرحله‌ای کل تصویر (vidstab) و صاف‌کردن پرسپکتیو ۴ گوشه به‌صورت واقعی اجرا می‌شوند. برای ردیابی خودکار گوشه‌ها در هر فریم (lock / isolate / inplace با خروجی شفاف WebM) از دستور Termux پایین استفاده کنید.'
                : 'This studio runs real 2-pass vidstab global stabilization and 4-corner perspective straightening. For frame-by-frame sub-pixel corner tracking (lock/isolate/inplace with WebM alpha), copy the Termux command below.'}
            </p>
          </div>
          <CommandBox title={fa ? 'دستور Termux' : 'Termux CLI'} command={cliCommand} />
        </div>
      </div>

      {job.result && (
        <div className="rounded-xl border border-emerald-500/30 bg-zinc-900/80 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-emerald-400">{fa ? 'پردازش کامل شد' : 'Stabilization Complete'}</h3>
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
