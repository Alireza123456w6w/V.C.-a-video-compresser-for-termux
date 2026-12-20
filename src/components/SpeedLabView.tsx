import React, { useState } from 'react';
import { Gauge, AlertCircle } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import { safeJson } from '../lib/api';
import { useSingleJob } from '../hooks/useJobProgress';
import { DropZone } from './DropZone';
import { ProgressBar } from './ProgressBar';

interface RaceEntry {
  preset: string;
  codec: string;
  speedX: number;
  estimatedBytes: number;
  estimatedTimeSec: number;
  savedPercent: number;
  ssim: number | null;
}

interface RaceResult {
  originalBytes: number;
  duration: number;
  sampleSec: number;
  goal: string;
  recommended: string;
  results: RaceEntry[];
}

interface SpeedLabViewProps {
  lang: 'fa' | 'en';
  onApplyPreset: (preset: string) => void;
}

export const SpeedLabView: React.FC<SpeedLabViewProps> = ({ lang, onApplyPreset }) => {
  const fa = lang === 'fa';
  const [file, setFile] = useState<File | null>(null);
  const [goal, setGoal] = useState<'balanced' | 'speed' | 'size' | 'quality'>('balanced');
  const job = useSingleJob<RaceResult>();

  const startRace = async () => {
    if (!file) return;
    job.reset();
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('goal', goal);
      const res = await fetch('/api/race', { method: 'POST', body: fd });
      const data = await safeJson<{ jobId: string }>(res, 'Race failed to start', fa);
      job.watch(data.jobId);
    } catch (err) {
      job.setError((err as Error).message);
    }
  };

  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
        <div>
          <h2 className="text-sm font-semibold text-zinc-100">
            {fa ? 'آزمایشگاه سرعت و Auto-Tune (vc --race / --tune)' : 'Speed Lab & Auto-Tune'}
          </h2>
          <p className="mt-1 text-xs text-zinc-400">
            {fa
              ? 'یک نمونه کوتاه از ویدیو را با تمام پریست‌های سرور مقایسه می‌کند و سرعت واقعی، حجم تخمینی و امتیاز کیفیت SSIM را می‌سنجد.'
              : 'Races available presets on a short sample of your video, measuring real speed, projected size, and SSIM quality score.'}
          </p>
        </div>

        <DropZone
          file={file}
          onFileChange={(f) => {
            setFile(f);
            job.reset();
          }}
          label={fa ? 'ویدیو را برای بنچمارک انتخاب کنید' : 'Drop a video to benchmark presets'}
          compact
        />

        <div className="flex flex-wrap items-center gap-3">
          <div className="flex items-center gap-1 rounded-lg bg-zinc-950 p-1">
            {(['balanced', 'speed', 'size', 'quality'] as const).map((g) => (
              <button
                key={g}
                type="button"
                onClick={() => setGoal(g)}
                className={`rounded-md px-3 py-1.5 text-xs font-medium transition ${
                  goal === g ? 'bg-zinc-800 text-emerald-300' : 'text-zinc-400 hover:text-zinc-200'
                }`}
              >
                {g}
              </button>
            ))}
          </div>

          <button
            type="button"
            disabled={!file || job.busy}
            onClick={startRace}
            className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-4 py-2 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
          >
            <Gauge className="h-4 w-4" />
            {fa ? 'شروع مسابقه پریست‌ها' : 'Run Preset Race'}
          </button>
        </div>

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
          <div className="flex items-center gap-2 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-300">
            <AlertCircle className="h-4 w-4 shrink-0" />
            <span>{job.error}</span>
          </div>
        )}
      </div>

      {job.result && (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-zinc-100">
                {fa ? 'پیشنهاد Auto-Tune:' : 'Auto-Tune Recommendation:'}{' '}
                <span className="font-mono text-emerald-400">{job.result.recommended}</span>
              </h3>
              <p className="text-xs text-zinc-500 font-mono" dir="ltr">
                Sample: {job.result.sampleSec}s · Original: {formatBytes(job.result.originalBytes)}
              </p>
            </div>
            <button
              type="button"
              onClick={() => onApplyPreset(job.result!.recommended)}
              className="rounded-lg bg-emerald-500 px-4 py-2 text-xs font-semibold text-zinc-950 hover:bg-emerald-400"
            >
              {fa ? `اعمال ${job.result.recommended} در فشرده‌سازی` : `Use "${job.result.recommended}"`}
            </button>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead className="border-b border-zinc-800 text-zinc-500">
                <tr>
                  <th className="py-2 text-start font-medium">Preset</th>
                  <th className="py-2 text-start font-medium">Codec</th>
                  <th className="py-2 text-end font-medium">Speed</th>
                  <th className="py-2 text-end font-medium">Est. Size</th>
                  <th className="py-2 text-end font-medium">Saved</th>
                  <th className="py-2 text-end font-medium">Est. Time</th>
                  <th className="py-2 text-end font-medium">SSIM</th>
                  <th className="py-2 text-end font-medium">{fa ? 'انتخاب' : 'Apply'}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-zinc-800/70 font-mono tabular-nums">
                {job.result.results.map((r) => (
                  <tr
                    key={r.preset}
                    className={r.preset === job.result?.recommended ? 'bg-emerald-500/5' : ''}
                  >
                    <td className="py-2.5 font-semibold text-emerald-400">{r.preset}</td>
                    <td className="py-2.5 text-zinc-400">{r.codec}</td>
                    <td className="py-2.5 text-end text-zinc-200">{r.speedX}x</td>
                    <td className="py-2.5 text-end text-zinc-200" dir="ltr">{formatBytes(r.estimatedBytes)}</td>
                    <td className="py-2.5 text-end text-zinc-300" dir="ltr">-{r.savedPercent}%</td>
                    <td className="py-2.5 text-end text-zinc-400" dir="ltr">~{r.estimatedTimeSec}s</td>
                    <td className="py-2.5 text-end text-zinc-200">{r.ssim ?? '-'}</td>
                    <td className="py-2.5 text-end">
                      <button
                        type="button"
                        onClick={() => onApplyPreset(r.preset)}
                        className="font-sans text-emerald-400 hover:underline"
                      >
                        {fa ? 'اعمال' : 'Use'}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
};
