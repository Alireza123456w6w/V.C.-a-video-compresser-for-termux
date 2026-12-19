import { useCallback, useEffect, useRef, useState } from 'react';

export interface LiveProgress {
  percent: number;
  outTimeSec: number;
  totalDurationSec: number;
  speed: string;
  fps: number;
  outBytes: number;
  etaSec: number | null;
}

export interface JobEvent<T = unknown> {
  id: string;
  status: 'queued' | 'running' | 'done' | 'error' | 'cancelled';
  stage: string;
  progress: LiveProgress;
  result?: T;
  error?: string;
}

export function subscribeJob<T = unknown>(
  jobId: string,
  onEvent: (ev: JobEvent<T>) => void
): () => void {
  const es = new EventSource(`/api/jobs/${jobId}/events`);
  es.onmessage = (msg) => {
    try {
      const data = JSON.parse(msg.data) as JobEvent<T>;
      onEvent(data);
      if (data.status === 'done' || data.status === 'error' || data.status === 'cancelled') {
        es.close();
      }
    } catch {
      // ignore malformed chunk
    }
  };
  es.onerror = () => {
    es.close();
  };
  return () => es.close();
}

export async function cancelJob(jobId: string): Promise<void> {
  await fetch(`/api/jobs/${jobId}/cancel`, { method: 'POST' }).catch(() => undefined);
}

export function useSingleJob<T = unknown>() {
  const [jobId, setJobId] = useState<string | null>(null);
  const [status, setStatus] = useState<JobEvent['status'] | 'idle'>('idle');
  const [stage, setStage] = useState('');
  const [progress, setProgress] = useState<LiveProgress>({
    percent: 0,
    outTimeSec: 0,
    totalDurationSec: 0,
    speed: '-',
    fps: 0,
    outBytes: 0,
    etaSec: null,
  });
  const [result, setResult] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const unsubRef = useRef<(() => void) | null>(null);

  const reset = useCallback(() => {
    unsubRef.current?.();
    unsubRef.current = null;
    setJobId(null);
    setStatus('idle');
    setStage('');
    setResult(null);
    setError(null);
    setProgress({
      percent: 0,
      outTimeSec: 0,
      totalDurationSec: 0,
      speed: '-',
      fps: 0,
      outBytes: 0,
      etaSec: null,
    });
  }, []);

  const watch = useCallback((id: string) => {
    unsubRef.current?.();
    setJobId(id);
    setStatus('queued');
    setError(null);
    setResult(null);
    unsubRef.current = subscribeJob<T>(id, (ev) => {
      setStatus(ev.status);
      setStage(ev.stage || '');
      if (ev.progress) setProgress(ev.progress);
      if (ev.status === 'done' && ev.result !== undefined) setResult(ev.result);
      if (ev.status === 'error') setError(ev.error || 'Job failed.');
    });
  }, []);

  const cancel = useCallback(async () => {
    if (jobId) await cancelJob(jobId);
  }, [jobId]);

  useEffect(() => {
    return () => {
      unsubRef.current?.();
    };
  }, []);

  return {
    jobId,
    status,
    busy: status === 'queued' || status === 'running',
    stage,
    progress,
    result,
    error,
    setError,
    watch,
    cancel,
    reset,
  };
}
