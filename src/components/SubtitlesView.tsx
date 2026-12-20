import React, { useMemo, useState } from 'react';
import { Subtitles, Download, Loader2, AlertCircle, FileText, Trash2, Search } from 'lucide-react';
import { SUB_ENCODINGS, formatBytes } from '../shared/presets';
import { decodeSubtitleBytes } from '../lib/subtitleEncoding';
import { safeJson } from '../lib/api';
import { useSingleJob } from '../hooks/useJobProgress';
import { DropZone } from './DropZone';
import { ProgressBar } from './ProgressBar';
import { CommandBox } from './CommandBox';

interface SubResult {
  filename: string;
  sizeBytes: number;
  url: string;
  downloadUrl: string;
  playableInBrowser: boolean;
}

interface SubTrack {
  index: number;
  subIndex: number;
  codec: string;
  language: string;
  title: string;
}

export const SubtitlesView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [videoFile, setVideoFile] = useState<File | null>(null);
  const [subFile, setSubFile] = useState<File | null>(null);
  const [encoding, setEncoding] = useState<string>('auto');
  const [fixPersian, setFixPersian] = useState<boolean>(true);
  const [detectedEncoding, setDetectedEncoding] = useState<string>('');
  const [subText, setSubText] = useState<string>('');
  const [mode, setMode] = useState<'soft' | 'burn'>('soft');
  const [format, setFormat] = useState<'mkv' | 'mp4'>('mkv');
  const [subLang, setSubLang] = useState<string>('fas');
  const [fontSize, setFontSize] = useState<number>(22);
  const [makeDefault, setMakeDefault] = useState<boolean>(true);

  const [tracks, setTracks] = useState<SubTrack[] | null>(null);
  const [trackBusy, setTrackBusy] = useState(false);
  const [trackResult, setTrackResult] = useState<{ label: string; downloadUrl: string } | null>(null);

  const job = useSingleJob<SubResult>();

  const loadSubtitle = async (f: File | null, enc: string, normFa: boolean) => {
    setSubFile(f);
    job.reset();
    if (!f) {
      setSubText('');
      setDetectedEncoding('');
      return;
    }
    const buf = new Uint8Array(await f.arrayBuffer());
    const decoded = decodeSubtitleBytes(buf, enc, normFa);
    setDetectedEncoding(decoded.detectedEncoding);
    setSubText(decoded.text);
  };

  const reDecode = async (enc: string, normFa: boolean) => {
    setEncoding(enc);
    setFixPersian(normFa);
    if (subFile) await loadSubtitle(subFile, enc, normFa);
  };

  const handleDownloadUtf8 = () => {
    if (!subText) return;
    const blob = new Blob([subText], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${(subFile?.name || 'subtitle').replace(/\.[^.]+$/, '')}.utf8.srt`;
    a.click();
    URL.revokeObjectURL(url);
  };

  const handleMerge = async () => {
    if (!videoFile || !subText) return;
    job.reset();
    try {
      const utf8Sub = new File([new Blob([subText], { type: 'text/plain;charset=utf-8' })], 'subtitle.srt', {
        type: 'text/plain',
      });
      const fd = new FormData();
      fd.append('video', videoFile);
      fd.append('subtitle', utf8Sub);
      fd.append('mode', mode);
      fd.append('format', format);
      fd.append('lang', subLang);
      fd.append('fontSize', String(fontSize));
      fd.append('makeDefault', String(makeDefault));
      const res = await fetch('/api/subtitles/start', { method: 'POST', body: fd });
      const data = await safeJson<{ jobId: string }>(res, 'Subtitle job failed', fa);
      job.watch(data.jobId);
    } catch (err) {
      job.setError((err as Error).message);
    }
  };

  const inspectTracks = async () => {
    if (!videoFile) return;
    setTrackBusy(true);
    setTracks(null);
    setTrackResult(null);
    try {
      const fd = new FormData();
      fd.append('video', videoFile);
      const res = await fetch('/api/subtitles/inspect', { method: 'POST', body: fd });
      const data = await safeJson<{ tracks?: any[] }>(res, 'Inspect failed', fa);
      setTracks(data.tracks ?? []);
    } catch (err) {
      job.setError((err as Error).message);
    } finally {
      setTrackBusy(false);
    }
  };

  const extractTrack = async (subIndex: number) => {
    if (!videoFile) return;
    setTrackBusy(true);
    try {
      const fd = new FormData();
      fd.append('video', videoFile);
      fd.append('subIndex', String(subIndex));
      const res = await fetch('/api/subtitles/extract', { method: 'POST', body: fd });
      const data = await safeJson<{ filename: string; downloadUrl: string }>(res, 'Extract failed', fa);
      setTrackResult({ label: data.filename, downloadUrl: data.downloadUrl });
    } catch (err) {
      job.setError((err as Error).message);
    } finally {
      setTrackBusy(false);
    }
  };

  const removeAllTracks = async () => {
    if (!videoFile) return;
    setTrackBusy(true);
    try {
      const fd = new FormData();
      fd.append('video', videoFile);
      const res = await fetch('/api/subtitles/remove', { method: 'POST', body: fd });
      const data = await safeJson<{ filename: string; downloadUrl: string }>(res, 'Remove failed', fa);
      setTrackResult({ label: data.filename, downloadUrl: data.downloadUrl });
    } catch (err) {
      job.setError((err as Error).message);
    } finally {
      setTrackBusy(false);
    }
  };

  const cliCommand = useMemo(() => {
    const v = `"${(videoFile?.name ?? 'movie.mp4').replace(/["\\]/g, '')}"`;
    const s = `"${(subFile?.name ?? 'movie.srt').replace(/["\\]/g, '')}"`;
    if (mode === 'burn') return `vc -y --srt-burn ${s} ${v}`;
    return `vc -y --srt ${s}${format === 'mkv' ? ' --mkv' : ''} ${v}`;
  }, [videoFile, subFile, mode, format]);

  return (
    <div className="min-w-0 space-y-6">
      <div className="grid min-w-0 gap-6 xl:grid-cols-12">
        <div className="min-w-0 space-y-5 xl:col-span-7">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'تبدیل انکودینگ زیرنویس (Windows-1256 / UTF-16 → UTF-8)' : 'Subtitle Encoding Converter'}
            </h2>
            <DropZone
              file={subFile}
              accept=".srt,.vtt,.ass,.ssa,.txt"
              onFileChange={(f) => void loadSubtitle(f, encoding, fixPersian)}
              label={fa ? 'فایل زیرنویس (.srt) را انتخاب کنید' : 'Drop an .srt subtitle file here'}
              compact
            />

            <div className="flex flex-wrap items-center gap-4">
              <label className="min-w-[220px] flex-1 space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'انکودینگ ورودی' : 'Source Encoding'}</span>
                <select
                  value={encoding}
                  onChange={(e) => void reDecode(e.target.value, fixPersian)}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                >
                  {SUB_ENCODINGS.map((enc) => (
                    <option key={enc.id} value={enc.id}>{enc.label}</option>
                  ))}
                </select>
              </label>
              <label className="mt-4 flex items-center gap-2 text-xs text-zinc-300">
                <input
                  type="checkbox"
                  checked={fixPersian}
                  onChange={(e) => void reDecode(encoding, e.target.checked)}
                  className="accent-emerald-500"
                />
                {fa ? 'اصلاح ي/ك → ی/ک' : 'Normalize ي/ك → ی/ک'}
              </label>
            </div>

            {detectedEncoding && (
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                <span className="text-zinc-400">
                  {fa ? 'تشخیص:' : 'Detected:'} <span className="font-mono text-emerald-400">{detectedEncoding}</span>
                </span>
                <button
                  type="button"
                  onClick={handleDownloadUtf8}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-200 hover:border-emerald-500/50"
                >
                  <FileText className="h-3.5 w-3.5 text-emerald-400" />
                  {fa ? 'دانلود UTF-8' : 'Download UTF-8'}
                </button>
              </div>
            )}

            {subText && (
              <textarea
                value={subText}
                onChange={(e) => setSubText(e.target.value)}
                rows={7}
                dir="auto"
                className="w-full rounded-lg border border-zinc-800 bg-zinc-950 p-3 font-mono text-xs text-zinc-200 focus:border-emerald-500/50 focus:outline-none"
              />
            )}
          </div>
        </div>

        <div className="min-w-0 space-y-4 xl:col-span-5">
          <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'چسباندن، حک یا مدیریت ترک‌ها' : 'Embed, Burn & Track Tools'}
            </h2>
            <DropZone
              file={videoFile}
              onFileChange={(f) => {
                setVideoFile(f);
                setTracks(null);
                setTrackResult(null);
                job.reset();
              }}
              label={fa ? 'فایل ویدیو را انتخاب کنید' : 'Drop a video file here'}
              compact
            />

            <div className="flex flex-wrap gap-2">
              <button
                type="button"
                disabled={!videoFile || trackBusy}
                onClick={inspectTracks}
                className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-200 hover:border-emerald-500/50 disabled:opacity-40"
              >
                {trackBusy ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Search className="h-3.5 w-3.5 text-emerald-400" />}
                {fa ? 'بررسی ترک‌ها' : 'Inspect Tracks'}
              </button>
              <button
                type="button"
                disabled={!videoFile || trackBusy}
                onClick={removeAllTracks}
                className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-200 hover:border-red-500/50 disabled:opacity-40"
              >
                <Trash2 className="h-3.5 w-3.5 text-zinc-400" />
                {fa ? 'حذف همه زیرنویس‌ها' : 'Strip All Subs'}
              </button>
            </div>

            {tracks !== null && (
              <div className="rounded-lg border border-zinc-800 bg-zinc-950 p-3 text-xs space-y-2">
                {tracks.length === 0 ? (
                  <p className="text-zinc-500">{fa ? 'هیچ ترک زیرنویسی یافت نشد.' : 'No embedded subtitle tracks found.'}</p>
                ) : (
                  tracks.map((t) => (
                    <div key={t.index} className="flex items-center justify-between gap-2 font-mono">
                      <span className="text-zinc-300" dir="ltr">
                        #{t.subIndex} · {t.codec} · {t.language}
                      </span>
                      <button
                        type="button"
                        onClick={() => void extractTrack(t.subIndex)}
                        className="font-sans text-emerald-400 hover:underline"
                      >
                        {fa ? 'استخراج SRT' : 'Extract'}
                      </button>
                    </div>
                  ))
                )}
              </div>
            )}

            {trackResult && (
              <div className="flex items-center justify-between rounded-lg border border-emerald-500/30 bg-emerald-500/10 px-3 py-2 text-xs">
                <span className="truncate text-emerald-300">{trackResult.label}</span>
                <a href={trackResult.downloadUrl} className="font-semibold text-emerald-400 hover:underline">
                  {fa ? 'دانلود' : 'Download'}
                </a>
              </div>
            )}

            <div className="grid grid-cols-2 gap-2 border-t border-zinc-800 pt-3">
              <button
                type="button"
                onClick={() => setMode('soft')}
                className={`rounded-lg border px-3 py-2 text-xs font-medium ${
                  mode === 'soft' ? 'border-emerald-500 bg-emerald-500/10 text-emerald-300' : 'border-zinc-700 bg-zinc-950 text-zinc-400'
                }`}
              >
                {fa ? 'نرم‌افزاری (Soft)' : 'Soft Embed'}
              </button>
              <button
                type="button"
                onClick={() => setMode('burn')}
                className={`rounded-lg border px-3 py-2 text-xs font-medium ${
                  mode === 'burn' ? 'border-emerald-500 bg-emerald-500/10 text-emerald-300' : 'border-zinc-700 bg-zinc-950 text-zinc-400'
                }`}
              >
                {fa ? 'حک دائمی (Burn)' : 'Hard Burn'}
              </button>
            </div>

            {mode === 'soft' ? (
              <div className="space-y-3 text-xs">
                <div className="grid grid-cols-2 gap-3">
                  <select value={format} onChange={(e) => setFormat(e.target.value as 'mkv' | 'mp4')} className="rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-zinc-100">
                    <option value="mkv">MKV</option>
                    <option value="mp4">MP4</option>
                  </select>
                  <input maxLength={3} value={subLang} onChange={(e) => setSubLang(e.target.value)} dir="ltr" className="rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-zinc-100" />
                </div>
                {format === 'mkv' && (
                  <label className="flex items-center gap-2 text-zinc-300">
                    <input type="checkbox" checked={makeDefault} onChange={(e) => setMakeDefault(e.target.checked)} className="accent-emerald-500" />
                    {fa ? 'تنظیم به عنوان زیرنویس پیش‌فرض' : 'Set as default track'}
                  </label>
                )}
              </div>
            ) : (
              <label className="block space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? `اندازه فونت (${fontSize})` : `Font Size (${fontSize})`}</span>
                <input type="range" min={14} max={48} value={fontSize} onChange={(e) => setFontSize(Number(e.target.value))} className="w-full accent-emerald-500" />
              </label>
            )}

            <button
              type="button"
              disabled={!videoFile || !subText || job.busy}
              onClick={handleMerge}
              className="flex w-full items-center justify-center gap-2 rounded-lg bg-emerald-500 px-4 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
            >
              <Subtitles className="h-4 w-4" />
              {mode === 'soft' ? (fa ? 'افزودن ترک زیرنویس' : 'Embed Subtitle') : fa ? 'حک دائمی زیرنویس' : 'Burn Subtitles'}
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

          <CommandBox title={fa ? 'معادل دستور Termux' : 'Equivalent Termux CLI'} command={cliCommand} />
        </div>
      </div>

      {job.result && (
        <div className="rounded-xl border border-emerald-500/30 bg-zinc-900/80 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-emerald-400">{fa ? 'زیرنویس اعمال شد' : 'Subtitle Applied'}</h3>
              <p className="text-xs text-zinc-400 font-mono" dir="ltr">
                {job.result.filename} · {formatBytes(job.result.sizeBytes)}
              </p>
            </div>
            <a href={job.result.downloadUrl} className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-4 py-2 text-xs font-semibold text-zinc-950 hover:bg-emerald-400">
              <Download className="h-4 w-4" />
              {fa ? 'دانلود خروجی' : 'Download'}
            </a>
          </div>
          {job.result.playableInBrowser && (
            <video controls src={job.result.url} className="max-h-96 w-full rounded-lg border border-zinc-800 bg-black" />
          )}
        </div>
      )}
    </div>
  );
};
