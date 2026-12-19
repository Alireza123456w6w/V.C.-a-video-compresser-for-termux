import { spawn, type ChildProcess } from 'node:child_process';

export interface FfmpegProgressUpdate {
  percent: number;
  outTimeSec: number;
  totalDurationSec: number;
  speed: string;
  fps: number;
  outBytes: number;
  etaSec: number | null;
}

export interface RunFfmpegOptions {
  args: string[];
  durationSec: number;
  timeoutMs?: number;
  onProgress?: (p: FfmpegProgressUpdate) => void;
  registerChild?: (child: ChildProcess) => void;
}

export function runFfmpegWithProgress(opts: RunFfmpegOptions): Promise<{ stderr: string }> {
  return new Promise((resolve, reject) => {
    const fullArgs = ['-progress', 'pipe:1', '-nostats', ...opts.args];
    const child = spawn('ffmpeg', fullArgs, { stdio: ['ignore', 'pipe', 'pipe'] });
    opts.registerChild?.(child);

    let stderr = '';
    let stdoutBuf = '';
    let currentSpeed = '';
    let currentFps = 0;
    let currentBytes = 0;
    let currentTimeUs = 0;
    let lastEmit = 0;
    let settled = false;

    const timer = setTimeout(() => {
      if (!settled) {
        settled = true;
        child.kill('SIGKILL');
        reject(new Error(`FFmpeg timed out after ${Math.round((opts.timeoutMs ?? 240_000) / 1000)}s.`));
      }
    }, opts.timeoutMs ?? 240_000);

    const emit = (force = false) => {
      if (!opts.onProgress) return;
      const now = Date.now();
      if (!force && now - lastEmit < 180) return;
      lastEmit = now;

      const outTimeSec = currentTimeUs / 1_000_000;
      const total = Math.max(0.1, opts.durationSec || 0);
      const rawPct = opts.durationSec > 0 ? (outTimeSec / total) * 100 : 0;
      const percent = Math.max(0, Math.min(99.5, Number(rawPct.toFixed(1))));

      let etaSec: number | null = null;
      const speedNum = parseFloat(currentSpeed);
      if (Number.isFinite(speedNum) && speedNum > 0.01 && opts.durationSec > outTimeSec) {
        etaSec = Math.round((opts.durationSec - outTimeSec) / speedNum);
      }

      opts.onProgress({
        percent,
        outTimeSec: Number(outTimeSec.toFixed(1)),
        totalDurationSec: Number(total.toFixed(1)),
        speed: currentSpeed || '-',
        fps: Number(currentFps.toFixed(1)),
        outBytes: currentBytes,
        etaSec,
      });
    };

    child.stdout.on('data', (chunk: Buffer) => {
      stdoutBuf += chunk.toString('utf8');
      const lines = stdoutBuf.split('\n');
      stdoutBuf = lines.pop() ?? '';

      for (const line of lines) {
        const eq = line.indexOf('=');
        if (eq === -1) continue;
        const key = line.slice(0, eq).trim();
        const val = line.slice(eq + 1).trim();
        if (key === 'out_time_us' || key === 'out_time_ms') {
          const parsed = Number(val);
          if (Number.isFinite(parsed) && parsed >= 0) currentTimeUs = parsed;
        } else if (key === 'speed') {
          currentSpeed = val === 'N/A' ? '' : val;
        } else if (key === 'fps') {
          const parsed = Number(val);
          if (Number.isFinite(parsed)) currentFps = parsed;
        } else if (key === 'total_size') {
          const parsed = Number(val);
          if (Number.isFinite(parsed) && parsed >= 0) currentBytes = parsed;
        } else if (key === 'progress') {
          emit(val === 'end');
        }
      }
    });

    child.stderr.on('data', (chunk: Buffer) => {
      if (stderr.length < 32_000) stderr += chunk.toString('utf8');
    });

    child.on('error', (err) => {
      clearTimeout(timer);
      if (!settled) {
        settled = true;
        reject(err);
      }
    });

    child.on('close', (code, signal) => {
      clearTimeout(timer);
      if (settled) return;
      settled = true;
      if (signal) {
        reject(new Error('Job cancelled.'));
      } else if (code !== 0) {
        const tail = stderr.split('\n').filter(Boolean).slice(-6).join(' ');
        reject(new Error(tail || `FFmpeg exited with code ${code}`));
      } else {
        opts.onProgress?.({
          percent: 100,
          outTimeSec: opts.durationSec,
          totalDurationSec: opts.durationSec,
          speed: currentSpeed || '-',
          fps: Number(currentFps.toFixed(1)),
          outBytes: currentBytes,
          etaSec: 0,
        });
        resolve({ stderr });
      }
    });
  });
}
