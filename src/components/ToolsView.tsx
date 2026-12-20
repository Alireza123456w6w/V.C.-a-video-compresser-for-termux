import React, { useState } from 'react';
import { Image, Music, LayoutGrid, Clapperboard, Loader2, Download, AlertCircle } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import { safeJson } from '../lib/api';
import { DropZone } from './DropZone';

type ToolTab = 'frames' | 'gif' | 'audio' | 'sheet';

export const ToolsView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [file, setFile] = useState<File | null>(null);
  const [tool, setTool] = useState<ToolTab>('frames');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // frames options
  const [start, setStart] = useState('0');
  const [end, setEnd] = useState('10');
  const [step, setStep] = useState('key');
  const [frameFmt, setFrameFmt] = useState<'jpg' | 'png' | 'webp'>('jpg');
  const [frameHeight, setFrameHeight] = useState(480);

  // gif options
  const [gifStart, setGifStart] = useState('0');
  const [gifDuration, setGifDuration] = useState(4);
  const [gifFps, setGifFps] = useState(10);
  const [gifWidth, setGifWidth] = useState(420);

  // audio options
  const [audioFmt, setAudioFmt] = useState<'mp3' | 'm4a' | 'opus'>('mp3');
  const [audioBitrate, setAudioBitrate] = useState(128);

  // contact sheet options
  const [cols, setCols] = useState(3);
  const [rows, setRows] = useState(3);

  const [framesResult, setFramesResult] = useState<Array<{ name: string; url: string; downloadUrl: string }>>([]);
  const [singleResult, setSingleResult] = useState<{
    kind: 'gif' | 'audio' | 'sheet';
    filename: string;
    sizeBytes: number;
    url: string;
    downloadUrl: string;
  } | null>(null);

  const runTool = async () => {
    if (!file) return;
    setBusy(true);
    setError(null);
    setFramesResult([]);
    setSingleResult(null);
    try {
      const fd = new FormData();
      fd.append('file', file);
      let endpoint = '/api/tools/frames';
      if (tool === 'frames') {
        fd.append('start', start);
        fd.append('end', end);
        fd.append('step', step);
        fd.append('format', frameFmt);
        fd.append('maxHeight', String(frameHeight));
      } else if (tool === 'gif') {
        endpoint = '/api/tools/gif';
        fd.append('start', gifStart);
        fd.append('duration', String(gifDuration));
        fd.append('fps', String(gifFps));
        fd.append('width', String(gifWidth));
      } else if (tool === 'audio') {
        endpoint = '/api/tools/audio';
        fd.append('format', audioFmt);
        fd.append('bitrate', String(audioBitrate));
      } else {
        endpoint = '/api/tools/contact-sheet';
        fd.append('cols', String(cols));
        fd.append('rows', String(rows));
      }

      const res = await fetch(endpoint, { method: 'POST', body: fd });
      const data = await safeJson<any>(res, 'Tool failed', fa);

      if (tool === 'frames') {
        setFramesResult(data.frames || []);
      } else {
        setSingleResult({ kind: tool, ...data });
      }
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-5">
        <DropZone
          file={file}
          onFileChange={(f) => {
            setFile(f);
            setFramesResult([]);
            setSingleResult(null);
            setError(null);
          }}
          label={fa ? 'فایل ویدیو را برای ابزارهای رسانه انتخاب کنید' : 'Drop a video here for media tools'}
          compact
        />

        <div className="grid gap-2 sm:grid-cols-4">
          {[
            { id: 'frames' as const, label: fa ? 'استخراج فریم' : 'Frames', icon: Image },
            { id: 'gif' as const, label: fa ? 'ساخت GIF' : 'GIF Maker', icon: Clapperboard },
            { id: 'audio' as const, label: fa ? 'استخراج صدا' : 'Extract Audio', icon: Music },
            { id: 'sheet' as const, label: fa ? 'شیت بندانگشتی' : 'Contact Sheet', icon: LayoutGrid },
          ].map(({ id, label, icon: Icon }) => (
            <button
              key={id}
              type="button"
              onClick={() => {
                setTool(id);
                setError(null);
              }}
              className={`flex items-center justify-center gap-2 rounded-xl border px-3 py-2.5 text-sm font-medium transition ${
                tool === id
                  ? 'border-emerald-500 bg-emerald-500/10 text-emerald-300'
                  : 'border-zinc-800 bg-zinc-950 text-zinc-400 hover:border-zinc-600'
              }`}
            >
              <Icon className="h-4 w-4" />
              {label}
            </button>
          ))}
        </div>

        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {tool === 'frames' && (
            <>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'شروع (ثانیه/زمان)' : 'Start Time'}</span>
                <input
                  value={start}
                  onChange={(e) => setStart(e.target.value)}
                  dir="ltr"
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'پایان' : 'End Time'}</span>
                <input
                  value={end}
                  onChange={(e) => setEnd(e.target.value)}
                  dir="ltr"
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'گام (key یا عدد)' : 'Step (key or N)'}</span>
                <input
                  value={step}
                  onChange={(e) => setStep(e.target.value)}
                  dir="ltr"
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'فرمت / حداکثر ارتفاع' : 'Format'}</span>
                <div className="flex gap-2">
                  <select
                    value={frameFmt}
                    onChange={(e) => setFrameFmt(e.target.value as 'jpg' | 'png' | 'webp')}
                    className="w-1/2 rounded-lg border border-zinc-700 bg-zinc-950 px-2 py-2 text-sm text-zinc-100"
                  >
                    <option value="jpg">JPG</option>
                    <option value="png">PNG</option>
                    <option value="webp">WebP</option>
                  </select>
                  <input
                    type="number"
                    value={frameHeight}
                    onChange={(e) => setFrameHeight(Number(e.target.value) || 0)}
                    className="w-1/2 rounded-lg border border-zinc-700 bg-zinc-950 px-2 py-2 text-sm text-zinc-100"
                  />
                </div>
              </label>
            </>
          )}

          {tool === 'gif' && (
            <>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'شروع' : 'Start Time'}</span>
                <input
                  value={gifStart}
                  onChange={(e) => setGifStart(e.target.value)}
                  dir="ltr"
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'مدت (ثانیه)' : 'Duration (sec)'}</span>
                <input
                  type="number"
                  min={1}
                  max={20}
                  value={gifDuration}
                  onChange={(e) => setGifDuration(Number(e.target.value) || 4)}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">FPS</span>
                <input
                  type="number"
                  min={4}
                  max={24}
                  value={gifFps}
                  onChange={(e) => setGifFps(Number(e.target.value) || 10)}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'عرض (px)' : 'Width (px)'}</span>
                <input
                  type="number"
                  min={160}
                  max={720}
                  value={gifWidth}
                  onChange={(e) => setGifWidth(Number(e.target.value) || 420)}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
            </>
          )}

          {tool === 'audio' && (
            <>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'فرمت صدا' : 'Audio Format'}</span>
                <select
                  value={audioFmt}
                  onChange={(e) => setAudioFmt(e.target.value as 'mp3' | 'm4a' | 'opus')}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                >
                  <option value="mp3">MP3</option>
                  <option value="m4a">M4A (AAC)</option>
                  <option value="opus">Opus</option>
                </select>
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'بیت‌ریت (kbps)' : 'Bitrate (kbps)'}</span>
                <select
                  value={audioBitrate}
                  onChange={(e) => setAudioBitrate(Number(e.target.value))}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                >
                  <option value={64}>64 kbps</option>
                  <option value={96}>96 kbps</option>
                  <option value={128}>128 kbps</option>
                  <option value={192}>192 kbps</option>
                  <option value={256}>256 kbps</option>
                </select>
              </label>
            </>
          )}

          {tool === 'sheet' && (
            <>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'ستون‌ها' : 'Columns'}</span>
                <input
                  type="number"
                  min={2}
                  max={5}
                  value={cols}
                  onChange={(e) => setCols(Number(e.target.value) || 3)}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
              <label className="space-y-1 text-xs">
                <span className="text-zinc-400">{fa ? 'ردیف‌ها' : 'Rows'}</span>
                <input
                  type="number"
                  min={2}
                  max={5}
                  value={rows}
                  onChange={(e) => setRows(Number(e.target.value) || 3)}
                  className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
                />
              </label>
            </>
          )}
        </div>

        <button
          type="button"
          disabled={!file || busy}
          onClick={runTool}
          className="inline-flex items-center gap-2 rounded-xl bg-emerald-500 px-5 py-2.5 text-sm font-semibold text-zinc-950 transition hover:bg-emerald-400 disabled:opacity-40"
        >
          {busy && <Loader2 className="h-4 w-4 animate-spin" />}
          {fa ? 'اجرای ابزار' : 'Run Tool'}
        </button>

        {error && (
          <div className="flex items-start gap-2 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-300">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{error}</span>
          </div>
        )}
      </div>

      {framesResult.length > 0 && (
        <div className="rounded-2xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-3">
          <h3 className="text-sm font-semibold text-emerald-400">
            {fa ? `${framesResult.length} فریم استخراج شد` : `Extracted ${framesResult.length} Frames`}
          </h3>
          <div className="grid gap-3 grid-cols-2 sm:grid-cols-3 md:grid-cols-4">
            {framesResult.map((f) => (
              <div key={f.name} className="overflow-hidden rounded-xl border border-zinc-800 bg-zinc-950">
                <img src={f.url} alt={f.name} className="aspect-video w-full object-cover" />
                <div className="flex items-center justify-between px-2.5 py-2 text-[11px]">
                  <span className="truncate font-mono text-zinc-400">{f.name}</span>
                  <a href={f.downloadUrl} className="text-emerald-400 hover:text-emerald-300">
                    <Download className="h-3.5 w-3.5" />
                  </a>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {singleResult && (
        <div className="rounded-2xl border border-emerald-500/30 bg-zinc-900/80 p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h3 className="text-base font-semibold text-emerald-400">{singleResult.filename}</h3>
              <p className="text-xs text-zinc-400" dir="ltr">
                {formatBytes(singleResult.sizeBytes)}
              </p>
            </div>
            <a
              href={singleResult.downloadUrl}
              className="inline-flex items-center gap-2 rounded-xl bg-emerald-500 px-4 py-2 text-sm font-semibold text-zinc-950 transition hover:bg-emerald-400"
            >
              <Download className="h-4 w-4" />
              {fa ? 'دانلود' : 'Download'}
            </a>
          </div>
          {singleResult.kind === 'audio' ? (
            <audio controls src={singleResult.url} className="w-full" />
          ) : (
            <img
              src={singleResult.url}
              alt={singleResult.filename}
              className="max-h-[480px] rounded-xl border border-zinc-800 bg-black"
            />
          )}
        </div>
      )}
    </div>
  );
};
