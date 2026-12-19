import React from 'react';
import { X } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import type { LiveProgress } from '../hooks/useJobProgress';

interface ProgressBarProps {
  percent: number;
  stage?: string;
  progress?: LiveProgress;
  onCancel?: () => void;
  lang: 'fa' | 'en';
}

export const ProgressBar: React.FC<ProgressBarProps> = ({
  percent,
  stage,
  progress,
  onCancel,
  lang,
}) => {
  const fa = lang === 'fa';
  const pct = Math.max(0, Math.min(100, percent));

  return (
    <div className="space-y-2 rounded-xl border border-zinc-800 bg-zinc-950 p-3.5">
      <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
        <span className="truncate font-medium text-zinc-200">{stage || (fa ? 'در حال پردازش' : 'Processing')}</span>
        <div className="flex items-center gap-3 font-mono tabular-nums text-zinc-400" dir="ltr">
          {progress && progress.speed && progress.speed !== '-' && <span>{progress.speed}</span>}
          {progress && progress.fps > 0 && <span>{progress.fps} fps</span>}
          {progress && progress.outBytes > 0 && <span>{formatBytes(progress.outBytes)}</span>}
          {progress && progress.etaSec !== null && progress.etaSec > 0 && (
            <span>ETA {progress.etaSec}s</span>
          )}
          <span className="font-semibold text-emerald-400">{pct.toFixed(1)}%</span>
          {onCancel && (
            <button
              type="button"
              onClick={onCancel}
              className="rounded border border-zinc-700 px-1.5 py-0.5 text-zinc-400 transition hover:border-red-500/60 hover:text-red-300"
              aria-label="Cancel job"
            >
              <X className="h-3 w-3" />
            </button>
          )}
        </div>
      </div>
      <div className="h-2 w-full overflow-hidden rounded-full bg-zinc-800">
        <div
          className="h-full rounded-full bg-emerald-500 transition-[transform] duration-200 ease-out origin-left"
          style={{ width: `${pct}%` }}
        />
      </div>
    </div>
  );
};
