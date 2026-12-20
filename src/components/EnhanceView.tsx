import React, { useMemo, useState } from 'react';
import { Sparkles, ScanSearch, Download, Loader2, AlertCircle } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import { safeJson } from '../lib/api';
import { useSingleJob } from '../hooks/useJobProgress';
import { DropZone } from './DropZone';
import { ProgressBar } from './ProgressBar';
import { CommandBox } from './CommandBox';

interface AnalyzeMetrics {
  brightness: number;
  contrastSpan: number;
  saturation: number;
  bitsPerPixel: number;
  isSmall: boolean;
  isLowBitrate: boolean;
  isDark: boolean;
  isFlatContrast: boolean;
  isLowColor: boolean;
  recommended: {
    scale: string;
    deband: boolean;
    denoise: number;
    sharpen: number;
    colorBoost: boolean;
  };
}

interface EnhanceResult {
  filename: string;
  sizeBytes: number;
  appliedFilters: string[];
  url: string;
  downloadUrl: string;
}

export const EnhanceView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [file, setFile] = useState<File | null>(null);
  const [preset, setPreset] = useState<'auto' | 'restore' | 'upscale' | 'crisp' | 'clean'>('auto');
  const [level, setLevel] = useState<1 | 2 | 3>(2);
  const [scale, setScale] = useState<'auto' | 'none' | '2x' | '1080p' | '2160p'>('auto');
  const [denoise, setDenoise] = useState<'auto' | 'off' | '1' | '2' | '3'>('auto');
  const [deband, setDeband] = useState<'auto' | 'on' | 'off'>('auto');
  const [sharpen, setSharpen] = useState<'auto' | 'off' | '0.25' | '0.45' | '0.65' | '0.8'>('auto');
  const [color, setColor] = useState<'auto' | 'on' | 'off'>('auto');
  const [targetFps, setTargetFps] = useState<number>(0);
  const [analyzing, setAnalyzing] = useState(false);
  const [metrics, setMetrics] = useState<AnalyzeMetrics | null>(null);
  const job = useSingleJob<EnhanceResult>();

  const runAnalyze = async () => {
    if (!file) return;
    setAnalyzing(true);
    job.setError(null);
    try {
      const fd = new FormData();
      fd.append('file', file);
      const res = await fetch('/api/enhance/analyze', { method: 'POST', body: fd });
      const data = await safeJson<{ metrics: AnalyzeMetrics }>(res, 'Analyze failed', fa);
      setMetrics(data.metrics);
    } catch (err) {
      job.setError((err as Error).message);
    } finally {
      setAnalyzing(false);
    }
  };

  const runEnhance = async () => {
    if (!file) return;
    job.reset();
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('preset', preset);
      fd.append('level', String(level));
      fd.append('scale', scale);
      fd.append('denoise', denoise);
      fd.append('deband', deband);
      fd.append('sharpen', sharpen);
      fd.append('color', color);
      fd.append('targetFps', String(targetFps));
      const res = await fetch('/api/enhance/start', { method: 'POST', body: fd });
      const data = await safeJson<{ jobId: string }>(res, 'Enhance failed', fa);
      job.watch(data.jobId);
    } catch (err) {
      job.setError((err as Error).message);
    }
  };

  const cliCommand = useMemo(() => {
    const f = `"${(file?.name ?? 'video.mp4').replace(/["\\]/g, '')}"`;
    return `vc --enhance --enhance-preset ${preset} --enhance-level ${level} --enhance-scale ${scale} ${f}`;
  }, [file, preset, level, scale]);

  return (
    <div className="min-w-0 space-y-6">
      <div className="grid min-w-0 gap-6 xl:grid-cols-12">
        <div className="min-w-0 space-y-5 xl:col-span-8">
          <div className="min-w-0 overflow-hidden rounded-xl border border-zinc-800 bg-zinc-900/60 p-4 sm:p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'بهبود کیفیت ویدیو (آنالیز + فیلترهای کلاسیک FFmpeg)' : 'Video Enhancer (Analyze + Classic Filters)'}
            </h2>
            <DropZone
              file={file}
              onFileChange={(f) => {
                setFile(f);
                setMetrics(null);
                job.reset();
              }}
              label={fa ? 'ویدیو را انتخاب کنید' : 'Drop a video to analyze and enhance'}
              compact
            />

            <button
              type="button"
              disabled={!file || analyzing}
              onClick={runAnalyze}
              className="inline-flex items-center gap-2 rounded-lg border border-zinc-700 bg-zinc-950 px-4 py-2 text-xs font-medium text-zinc-200 hover:border-emerald-500/50 disabled:opacity-40"
            >
              {analyzing ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <ScanSearch className="h-3.5 w-3.5 text-emerald-400" />}
              {fa ? 'آنالیز کیفیت (vc --enhance-analyze)' : 'Analyze Footage'}
            </button>

            <div className="grid min-w-0 gap-3 grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 text-xs">
              <label className="block min-w-0 space-y-1">
                <span className="block text-zinc-400">{fa ? 'پریست بهبود' : 'Preset'}</span>
                <select value={preset} onChange={(e) => setPreset(e.target.value as typeof preset)} className="w-full min-w-0 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value="auto">auto</option>
                  <option value="restore">restore</option>
                  <option value="upscale">upscale</option>
                  <option value="crisp">crisp</option>
                  <option value="clean">clean</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'شدت (Level)' : 'Strength Level'}</span>
                <select value={level} onChange={(e) => setLevel(Number(e.target.value) as 1 | 2 | 3)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value={1}>1 — Gentle</option>
                  <option value={2}>2 — Normal</option>
                  <option value={3}>3 — Strong</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'بزرگ‌نمایی (Scale)' : 'Scale'}</span>
                <select value={scale} onChange={(e) => setScale(e.target.value as typeof scale)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value="auto">auto</option>
                  <option value="none">none</option>
                  <option value="2x">2x (Lanczos)</option>
                  <option value="1080p">1080p</option>
                  <option value="2160p">2160p</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'حذف نویز (hqdn3d)' : 'Denoise'}</span>
                <select value={denoise} onChange={(e) => setDenoise(e.target.value as typeof denoise)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value="auto">auto</option>
                  <option value="off">off</option>
                  <option value="1">1</option>
                  <option value="2">2</option>
                  <option value="3">3</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'حذف banding (gradfun)' : 'Deband'}</span>
                <select value={deband} onChange={(e) => setDeband(e.target.value as typeof deband)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value="auto">auto</option>
                  <option value="on">on</option>
                  <option value="off">off</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'وضوح (CAS)' : 'Sharpen (CAS)'}</span>
                <select value={sharpen} onChange={(e) => setSharpen(e.target.value as typeof sharpen)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value="auto">auto</option>
                  <option value="off">off</option>
                  <option value="0.25">0.25</option>
                  <option value="0.45">0.45</option>
                  <option value="0.65">0.65</option>
                  <option value="0.8">0.80</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'تصحیح رنگ و کنتراست' : 'Tone & Color'}</span>
                <select value={color} onChange={(e) => setColor(e.target.value as typeof color)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100">
                  <option value="auto">auto</option>
                  <option value="on">on</option>
                  <option value="off">off</option>
                </select>
              </label>
              <label className="space-y-1">
                <span className="text-zinc-400">{fa ? 'تبدیل FPS (اختیاری)' : 'Interpolate FPS (0=off)'}</span>
                <input type="number" min={0} max={60} value={targetFps} onChange={(e) => setTargetFps(Number(e.target.value) || 0)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-sm text-zinc-100" />
              </label>
            </div>

            <button
              type="button"
              disabled={!file || job.busy}
              onClick={runEnhance}
              className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-5 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
            >
              <Sparkles className="h-4 w-4" />
              {fa ? 'شروع بهبود کیفیت' : 'Enhance Video'}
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
          {metrics ? (
            <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-3 text-xs">
              <h3 className="text-sm font-semibold text-zinc-100">
                {fa ? 'نتایج آنالیز تصویر' : 'Signal Analysis'}
              </h3>
              <dl className="space-y-1.5 font-mono tabular-nums" dir="ltr">
                <div className="flex justify-between">
                  <dt className="text-zinc-500">Brightness (YAVG)</dt>
                  <dd className="text-zinc-200">{metrics.brightness}</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-zinc-500">Contrast Span</dt>
                  <dd className="text-zinc-200">{metrics.contrastSpan}</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-zinc-500">Saturation</dt>
                  <dd className="text-zinc-200">{metrics.saturation}</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-zinc-500">Bits / Pixel</dt>
                  <dd className="text-zinc-200">{metrics.bitsPerPixel}</dd>
                </div>
                <div className="flex justify-between border-t border-zinc-800 pt-1.5">
                  <dt className="text-zinc-500">Rec. Scale</dt>
                  <dd className="text-emerald-400">{metrics.recommended.scale}</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-zinc-500">Rec. Denoise / CAS</dt>
                  <dd className="text-emerald-400">
                    {metrics.recommended.denoise} / {metrics.recommended.sharpen}
                  </dd>
                </div>
              </dl>
            </div>
          ) : (
            <div className="rounded-xl border border-zinc-800 bg-zinc-900/40 p-5 text-xs text-zinc-400">
              {fa
                ? 'برای ارتقای هوش مصنوعی Real-ESRGAN (ncnn روی CPU گوشی) از دستور Termux پایین استفاده کنید.'
                : 'For Real-ESRGAN ncnn AI upscaling on device CPU, copy the Termux AI command from the Termux CLI tab.'}
            </div>
          )}

          <CommandBox
            title={fa ? 'دستور Termux (کلاسیک)' : 'Termux CLI (classic)'}
            command={cliCommand}
          />
          <CommandBox
            title={fa ? 'دستور Real-ESRGAN AI در Termux' : 'Termux AI Upscale (Real-ESRGAN)'}
            command={`vc --enhance --enhance-preset ai --ai-model lite "${(file?.name ?? 'video.mp4').replace(/["\\]/g, '')}"`}
          />
        </div>
      </div>

      {job.result && (
        <div className="rounded-xl border border-emerald-500/30 bg-zinc-900/80 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-emerald-400">{fa ? 'بهبود کیفیت انجام شد' : 'Enhancement Complete'}</h3>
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
          {job.result.appliedFilters.length > 0 && (
            <pre dir="ltr" className="overflow-x-auto rounded-lg bg-zinc-950 p-2.5 font-mono text-[11px] text-zinc-400">
              {job.result.appliedFilters.join(', ')}
            </pre>
          )}
          <video controls src={job.result.url} className="max-h-96 w-full rounded-lg border border-zinc-800 bg-black" />
        </div>
      )}
    </div>
  );
};
