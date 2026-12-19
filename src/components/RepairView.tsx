import React, { useMemo, useState } from 'react';
import {
  Wrench,
  Stethoscope,
  FlaskConical,
  Loader2,
  Download,
  AlertTriangle,
  CheckCircle2,
  Info,
  AlertCircle,
} from 'lucide-react';
import { formatBytes, formatDuration } from '../shared/presets';
import { useSingleJob } from '../hooks/useJobProgress';
import { DropZone } from './DropZone';
import { ProgressBar } from './ProgressBar';
import { CommandBox } from './CommandBox';

interface ProbeSummary {
  filename?: string;
  formatName: string;
  duration: number;
  sizeBytes: number;
  hasFaststart: boolean | null;
  video: {
    codec: string;
    pixFmt: string;
    width: number;
    height: number;
    fps: number;
    isVfr: boolean;
  } | null;
  problems: Array<{ severity: 'error' | 'warn' | 'info'; code: string; message: string }>;
}

interface RepairResult {
  filename: string;
  mode: string;
  url: string;
  downloadUrl: string;
  elapsedSec: number;
  outputSize: number;
  after: ProbeSummary;
}

interface RepairLabResult {
  bestId: string | null;
  runs: Array<{
    id: string;
    label: string;
    ok: boolean;
    elapsedSec: number;
    sizeBytes: number;
    remainingIssues: number;
    url?: string;
    downloadUrl?: string;
    error?: string;
  }>;
}

export const RepairView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [file, setFile] = useState<File | null>(null);
  const [mode, setMode] = useState<'quickfix' | 'repair' | 'shift'>('quickfix');
  const [shiftMs, setShiftMs] = useState<number>(0);
  const [oldTv, setOldTv] = useState<boolean>(false);
  const [stereo, setStereo] = useState<boolean>(false);
  const [repairCrf, setRepairCrf] = useState<number>(16);
  const [diagBusy, setDiagBusy] = useState(false);
  const [diagError, setDiagError] = useState<string | null>(null);
  const [report, setReport] = useState<ProbeSummary | null>(null);

  const repairJob = useSingleJob<RepairResult>();
  const labJob = useSingleJob<RepairLabResult>();

  const cliCommand = useMemo(() => {
    const fname = `"${(file?.name ?? 'movie.mp4').replace(/["\\]/g, '')}"`;
    if (mode === 'quickfix') return `vc --quickfix ${fname}`;
    if (mode === 'shift') return `vc --sync-shift ${shiftMs >= 0 ? `+${shiftMs}` : shiftMs} ${fname}`;
    const flags = ['vc', '--repair', `--repair-crf ${repairCrf}`];
    if (oldTv) flags.push('--oldtv');
    if (stereo) flags.push('--stereo');
    flags.push(fname);
    return flags.join(' ');
  }, [file, mode, shiftMs, oldTv, stereo, repairCrf]);

  const handleDiagnose = async () => {
    if (!file) return;
    setDiagBusy(true);
    setDiagError(null);
    setReport(null);
    try {
      const fd = new FormData();
      fd.append('file', file);
      const res = await fetch('/api/diagnose', { method: 'POST', body: fd });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Diagnosis failed');
      setReport(data);
    } catch (err) {
      setDiagError((err as Error).message);
    } finally {
      setDiagBusy(false);
    }
  };

  const handleRepair = async () => {
    if (!file) return;
    repairJob.reset();
    labJob.reset();
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('mode', mode);
      fd.append('shiftMs', String(shiftMs));
      fd.append('oldTv', String(oldTv));
      fd.append('stereo', String(stereo));
      fd.append('repairCrf', String(repairCrf));
      const res = await fetch('/api/repair/start', { method: 'POST', body: fd });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Repair failed');
      repairJob.watch(data.jobId);
    } catch (err) {
      repairJob.setError((err as Error).message);
    }
  };

  const handleRepairLab = async () => {
    if (!file) return;
    repairJob.reset();
    labJob.reset();
    try {
      const fd = new FormData();
      fd.append('file', file);
      const res = await fetch('/api/repair-lab', { method: 'POST', body: fd });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Repair Lab failed');
      labJob.watch(data.jobId);
    } catch (err) {
      labJob.setError((err as Error).message);
    }
  };

  const anyBusy = diagBusy || repairJob.busy || labJob.busy;

  return (
    <div className="space-y-6">
      <div className="grid gap-6 xl:grid-cols-12">
        <div className="space-y-5 xl:col-span-7">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'مرکز تعمیر، همگام‌سازی و Repair Lab' : 'Repair, Sync & Repair Lab'}
            </h2>
            <DropZone
              file={file}
              onFileChange={(f) => {
                setFile(f);
                setReport(null);
                repairJob.reset();
                labJob.reset();
                setDiagError(null);
              }}
              label={fa ? 'فایل ویدیو را انتخاب کنید' : 'Drop a video to diagnose or repair'}
              compact
            />
            <div className="flex flex-wrap gap-2">
              <button
                type="button"
                disabled={!file || anyBusy}
                onClick={handleDiagnose}
                className="inline-flex items-center gap-2 rounded-lg border border-zinc-700 bg-zinc-950 px-4 py-2 text-xs font-medium text-zinc-100 hover:border-emerald-500/60 disabled:opacity-40"
              >
                {diagBusy ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Stethoscope className="h-3.5 w-3.5 text-emerald-400" />}
                {fa ? 'بررسی سلامت' : 'Diagnose'}
              </button>
              <button
                type="button"
                disabled={!file || anyBusy}
                onClick={handleRepairLab}
                className="inline-flex items-center gap-2 rounded-lg border border-zinc-700 bg-zinc-950 px-4 py-2 text-xs font-medium text-zinc-100 hover:border-emerald-500/60 disabled:opacity-40"
              >
                <FlaskConical className="h-3.5 w-3.5 text-emerald-400" />
                {fa ? 'اجرای Repair Lab (تست همه روش‌ها)' : 'Run Repair Lab'}
              </button>
            </div>
          </div>

          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <div className="grid gap-2 sm:grid-cols-3">
              {[
                { id: 'quickfix' as const, title: 'Quick Fix', desc: fa ? 'Remux سریع + faststart' : 'Remux + faststart' },
                { id: 'repair' as const, title: 'Auto-Repair', desc: fa ? 'بازسازی H.264 CFR + AAC 48kHz' : 'H.264 CFR + AAC 48kHz' },
                { id: 'shift' as const, title: 'Sync Shift', desc: fa ? 'جابه‌جایی صدا (±ms)' : 'Shift audio (±ms)' },
              ].map((item) => (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setMode(item.id)}
                  className={`rounded-lg border p-3 text-start transition ${
                    mode === item.id ? 'border-emerald-500 bg-emerald-500/10' : 'border-zinc-800 bg-zinc-950/60 hover:border-zinc-600'
                  }`}
                >
                  <p className="font-mono text-xs font-semibold text-emerald-400">{item.title}</p>
                  <p className="mt-1 text-xs text-zinc-400">{item.desc}</p>
                </button>
              ))}
            </div>

            {mode === 'shift' && (
              <label className="block space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'میلی‌ثانیه (+ تاخیر، - جلوتر)' : 'Offset in ms (+ delay, - advance)'}</span>
                <input
                  type="number"
                  value={shiftMs}
                  onChange={(e) => setShiftMs(Number(e.target.value) || 0)}
                  className="w-44 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-sm text-zinc-100"
                />
              </label>
            )}

            {mode === 'repair' && (
              <div className="flex flex-wrap items-center gap-5 text-xs">
                <label className="space-y-1">
                  <span className="text-zinc-400">CRF ({repairCrf})</span>
                  <input type="range" min={14} max={28} value={repairCrf} onChange={(e) => setRepairCrf(Number(e.target.value))} className="block w-36 accent-emerald-500" />
                </label>
                <label className="flex items-center gap-2 text-zinc-300">
                  <input type="checkbox" checked={oldTv} onChange={(e) => setOldTv(e.target.checked)} className="accent-emerald-500" />
                  {fa ? 'تلویزیون قدیمی (--oldtv)' : 'Old TV (--oldtv)'}
                </label>
                <label className="flex items-center gap-2 text-zinc-300">
                  <input type="checkbox" checked={stereo} onChange={(e) => setStereo(e.target.checked)} className="accent-emerald-500" />
                  {fa ? 'استریو (--stereo)' : 'Stereo (--stereo)'}
                </label>
              </div>
            )}

            <button
              type="button"
              disabled={!file || anyBusy}
              onClick={handleRepair}
              className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-5 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
            >
              <Wrench className="h-4 w-4" />
              {fa ? 'اجرای تعمیر' : 'Run Repair'}
            </button>

            {repairJob.busy && (
              <ProgressBar
                lang={lang}
                percent={repairJob.progress.percent}
                stage={repairJob.stage}
                progress={repairJob.progress}
                onCancel={() => void repairJob.cancel()}
              />
            )}

            {labJob.busy && (
              <ProgressBar
                lang={lang}
                percent={labJob.progress.percent}
                stage={labJob.stage}
                progress={labJob.progress}
                onCancel={() => void labJob.cancel()}
              />
            )}

            {(diagError || repairJob.error || labJob.error) && (
              <div className="flex items-start gap-2 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-300">
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>{diagError || repairJob.error || labJob.error}</span>
              </div>
            )}
          </div>
        </div>

        <div className="space-y-4 xl:col-span-5">
          {report && (
            <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-3">
              <h3 className="text-sm font-semibold text-zinc-100">{fa ? 'گزارش بررسی فایل' : 'Diagnostic Report'}</h3>
              <div className="grid grid-cols-2 gap-2 text-xs font-mono tabular-nums">
                <div className="rounded-lg bg-zinc-950 p-2.5">
                  <p className="font-sans text-zinc-500">{fa ? 'حجم' : 'Size'}</p>
                  <p className="text-zinc-200" dir="ltr">{formatBytes(report.sizeBytes)}</p>
                </div>
                <div className="rounded-lg bg-zinc-950 p-2.5">
                  <p className="font-sans text-zinc-500">{fa ? 'مدت' : 'Duration'}</p>
                  <p className="text-zinc-200" dir="ltr">{formatDuration(report.duration)}</p>
                </div>
              </div>
              <div className="space-y-2">
                {report.problems.map((p, idx) => (
                  <div
                    key={`${p.code}-${idx}`}
                    className={`flex items-start gap-2 rounded-lg border p-2.5 text-xs ${
                      p.severity === 'error'
                        ? 'border-red-500/30 bg-red-500/10 text-red-300'
                        : p.severity === 'warn'
                        ? 'border-amber-500/30 bg-amber-500/10 text-amber-300'
                        : 'border-emerald-500/30 bg-emerald-500/10 text-emerald-300'
                    }`}
                  >
                    {p.severity === 'error' ? <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0" /> : p.severity === 'warn' ? <Info className="mt-0.5 h-3.5 w-3.5 shrink-0" /> : <CheckCircle2 className="mt-0.5 h-3.5 w-3.5 shrink-0" />}
                    <span dir="ltr">{p.message}</span>
                  </div>
                ))}
              </div>
            </div>
          )}

          <CommandBox title={fa ? 'معادل دستور Termux' : 'Equivalent Termux CLI'} command={cliCommand} />
        </div>
      </div>

      {labJob.result && (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-3">
          <h3 className="text-sm font-semibold text-zinc-100">{fa ? 'نتایج Repair Lab' : 'Repair Lab Results'}</h3>
          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead className="border-b border-zinc-800 text-zinc-500">
                <tr>
                  <th className="py-2 text-start font-medium">{fa ? 'روش' : 'Method'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'زمان' : 'Time'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'حجم' : 'Size'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'ایراد باقی‌مانده' : 'Issues Left'}</th>
                  <th className="py-2 text-end font-medium">{fa ? 'دریافت' : 'Action'}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-zinc-800/70 font-mono tabular-nums">
                {labJob.result.runs.map((r) => (
                  <tr key={r.id} className={r.id === labJob.result?.bestId ? 'bg-emerald-500/5' : ''}>
                    <td className="py-2.5 font-sans text-zinc-200">
                      {r.label} {r.id === labJob.result?.bestId ? (fa ? '· بهترین' : '· best') : ''}
                    </td>
                    <td className="py-2.5 text-end text-zinc-400">{r.elapsedSec}s</td>
                    <td className="py-2.5 text-end text-zinc-300" dir="ltr">{r.ok ? formatBytes(r.sizeBytes) : '-'}</td>
                    <td className="py-2.5 text-end text-zinc-200">{r.ok ? r.remainingIssues : 'err'}</td>
                    <td className="py-2.5 text-end">
                      {r.downloadUrl ? (
                        <a href={r.downloadUrl} className="font-sans text-emerald-400 hover:underline">
                          {fa ? 'دانلود' : 'Download'}
                        </a>
                      ) : (
                        <span className="text-red-400">fail</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {repairJob.result && (
        <div className="rounded-xl border border-emerald-500/30 bg-zinc-900/80 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-emerald-400">{fa ? 'تعمیر انجام شد' : 'Repair Complete'}</h3>
              <p className="text-xs text-zinc-400 font-mono" dir="ltr">
                {repairJob.result.filename} · {formatBytes(repairJob.result.outputSize)} · {repairJob.result.elapsedSec}s
              </p>
            </div>
            <a
              href={repairJob.result.downloadUrl}
              className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-4 py-2 text-xs font-semibold text-zinc-950 hover:bg-emerald-400"
            >
              <Download className="h-4 w-4" />
              {fa ? 'دانلود فایل' : 'Download'}
            </a>
          </div>
          <video controls src={repairJob.result.url} className="max-h-96 w-full rounded-lg border border-zinc-800 bg-black" />
        </div>
      )}
    </div>
  );
};
