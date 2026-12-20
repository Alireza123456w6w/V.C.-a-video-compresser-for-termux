import React, { useMemo, useRef, useState } from 'react';
import { CheckCircle2, XCircle, Upload, RefreshCw } from 'lucide-react';
import { VC_INSTALL_CMD } from '../shared/presets';
import { parseVcScriptTextSync } from '../shared/vcParserCore';
import { CommandBox } from './CommandBox';

export interface ParsedCliOption {
  flag: string;
  arg: string;
  description: string;
}

export interface ParsedCliSection {
  title: string;
  options: ParsedCliOption[];
}

export interface VcManifest {
  version: string;
  creator: string;
  website: string;
  sourceFile: string;
  updatedAt: string;
  presets: Array<{ id: string; label: string; description: string; codec: string; crf: number; speed: string; height: number; fps: number; audioBitrate: number; targetMb: number; defaultExt: string }>;
  cliSections: ParsedCliSection[];
  releaseNotes: Array<{ version: string; lines: string[] }>;
}

interface DoctorInfo {
  version: string;
  cores: number;
  ffmpegVersion: string | null;
  ffprobeVersion: string | null;
  opensslVersion: string | null;
  encoders: Record<string, boolean>;
  filters: Record<string, boolean>;
  platform: string;
}

interface TermuxBuilderViewProps {
  lang: 'fa' | 'en';
  doctor: DoctorInfo | null;
  manifest: VcManifest | null;
  staticMode?: boolean;
  onManifestUpdated: (next: VcManifest) => void;
}

export const TermuxBuilderView: React.FC<TermuxBuilderViewProps> = ({
  lang,
  doctor,
  manifest,
  staticMode = false,
  onManifestUpdated,
}) => {
  const fa = lang === 'fa';
  const fileRef = useRef<HTMLInputElement>(null);
  const [uploadBusy, setUploadBusy] = useState(false);
  const [uploadMsg, setUploadMsg] = useState<string | null>(null);
  const [uploadErr, setUploadErr] = useState<string | null>(null);
  const [search, setSearch] = useState('');
  const [selectedFlags, setSelectedFlags] = useState<Record<string, string>>({});
  const [targetFile, setTargetFile] = useState('movie.mp4');

  const handleUploadScript = async (file: File | undefined) => {
    if (!file) return;
    setUploadBusy(true);
    setUploadMsg(null);
    setUploadErr(null);
    try {
      const parseLocally = async () => {
        const text = await file.text();
        if (!/^VERSION=/m.test(text)) {
          throw new Error(fa ? 'فایل انتخاب‌شده یک اسکریپت معتبر vc.sh نیست.' : 'Selected file is not a valid vc.sh script.');
        }
        return parseVcScriptTextSync(text, file.name || 'vc.sh');
      };

      let data: VcManifest;
      if (staticMode) {
        data = await parseLocally();
      } else {
        const fd = new FormData();
        fd.append('script', file);
        const res = await fetch('/api/vc-manifest/upload', { method: 'POST', body: fd });
        if (res.ok) {
          data = await res.json();
        } else {
          const ct = res.headers.get('content-type') || '';
          if (ct.includes('application/json')) {
            const errBody = await res.json();
            throw new Error(errBody.error || 'Upload failed');
          }
          data = await parseLocally();
        }
      }

      onManifestUpdated(data);
      const totalOpts = data.cliSections.reduce((a: number, s: ParsedCliSection) => a + s.options.length, 0);
      setUploadMsg(
        fa
          ? `نسخه ${data.version} بارگذاری و همگام‌سازی شد (${data.presets.length} پریست، ${totalOpts} گزینه CLI)${staticMode ? ' [حالت مرورگر]' : ''}.`
          : `Synced vc.sh v${data.version} (${data.presets.length} presets, ${totalOpts} CLI options)${staticMode ? ' [Browser mode]' : ''}.`
      );
    } catch (err) {
      setUploadErr((err as Error).message);
    } finally {
      setUploadBusy(false);
    }
  };

  const toggleFlag = (flag: string, hasArg: boolean) => {
    setSelectedFlags((prev) => {
      const next = { ...prev };
      if (flag in next) delete next[flag];
      else next[flag] = hasArg ? '' : 'true';
      return next;
    });
  };

  const generatedCmd = useMemo(() => {
    const parts = ['vc'];
    for (const [flag, val] of Object.entries(selectedFlags)) {
      parts.push(flag);
      if (val && val !== 'true') parts.push(val);
    }
    if (targetFile.trim()) parts.push(`"${targetFile.replace(/["\\]/g, '')}"`);
    return parts.join(' ');
  }, [selectedFlags, targetFile]);

  const filteredSections = useMemo(() => {
    const sections = manifest?.cliSections ?? [];
    const q = search.trim().toLowerCase();
    if (!q) return sections;
    return sections
      .map((s) => ({
        ...s,
        options: s.options.filter(
          (o) =>
            o.flag.toLowerCase().includes(q) ||
            o.description.toLowerCase().includes(q) ||
            s.title.toLowerCase().includes(q)
        ),
      }))
      .filter((s) => s.options.length > 0);
  }, [manifest, search]);

  return (
    <div className="space-y-6">
      {/* Live vc.sh Version Auto-Sync */}
      <div className="rounded-xl border border-emerald-500/30 bg-zinc-900/70 p-5 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'همگام‌سازی خودکار با نسخه‌های جدید vc.sh' : 'Auto-Sync with Future vc.sh Releases'}
            </h2>
            <p className="mt-1 text-xs text-zinc-400">
              {fa
                ? 'هر زمان نسخه جدیدی از vc.sh ساختید، اینجا آپلود کنید تا شماره نسخه، پریست‌ها، تمام فلگ‌های جدید CLI و یادداشت‌های انتشار بدون تغییر کد سایت خودکار به‌روز شوند.'
                : 'Upload any newer vc.sh file to immediately parse and load its version, presets, new CLI flags, and changelog across the site — zero code changes required.'}
            </p>
          </div>
          <div className="shrink-0">
            <input
              ref={fileRef}
              type="file"
              accept=".sh"
              className="hidden"
              onChange={(e) => {
                void handleUploadScript(e.target.files?.[0]);
                e.target.value = '';
              }}
            />
            <button
              type="button"
              disabled={uploadBusy}
              onClick={() => fileRef.current?.click()}
              className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-4 py-2 text-xs font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
            >
              {uploadBusy ? <RefreshCw className="h-3.5 w-3.5 animate-spin" /> : <Upload className="h-3.5 w-3.5" />}
              {fa ? 'آپلود vc.sh جدید' : 'Upload New vc.sh'}
            </button>
          </div>
        </div>
        {manifest && (
          <p className="text-xs font-mono text-zinc-400" dir="ltr">
            Loaded: {manifest.sourceFile} · v{manifest.version} · {manifest.presets.length} presets ·{' '}
            {manifest.cliSections.reduce((a, s) => a + s.options.length, 0)} parsed flags
          </p>
        )}
        {uploadMsg && <p className="text-xs text-emerald-400">{uploadMsg}</p>}
        {uploadErr && <p className="text-xs text-red-400">{uploadErr}</p>}
      </div>

      {/* Dynamic Auto-Generated CLI Builder from vc.sh usage() */}
      <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <h3 className="text-sm font-semibold text-zinc-100">
            {fa ? 'سازنده خودکار دستورات (استخراج‌شده از vc.sh)' : 'Auto-Parsed CLI Builder (from vc.sh)'}
          </h3>
          <div className="flex items-center gap-2">
            <input
              value={targetFile}
              onChange={(e) => setTargetFile(e.target.value)}
              dir="ltr"
              placeholder="movie.mp4"
              className="w-36 rounded-lg border border-zinc-700 bg-zinc-950 px-2.5 py-1.5 font-mono text-xs text-zinc-100"
            />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder={fa ? 'جستجو در فلگ‌ها...' : 'Search flags...'}
              className="w-44 rounded-lg border border-zinc-700 bg-zinc-950 px-2.5 py-1.5 text-xs text-zinc-100"
            />
          </div>
        </div>

        <CommandBox title={fa ? 'دستور ساخته‌شده' : 'Generated Command'} command={generatedCmd} />

        <div className="max-h-96 space-y-4 overflow-y-auto pr-1">
          {filteredSections.map((sec) => (
            <div key={sec.title} className="space-y-2">
              <p className="text-xs font-semibold text-emerald-400">{sec.title}</p>
              <div className="grid gap-2 md:grid-cols-2">
                {sec.options.map((opt) => {
                  const active = opt.flag in selectedFlags;
                  return (
                    <div
                      key={`${sec.title}-${opt.flag}`}
                      className={`rounded-lg border p-2.5 text-xs transition ${
                        active ? 'border-emerald-500/60 bg-emerald-500/10' : 'border-zinc-800 bg-zinc-950'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <button
                          type="button"
                          onClick={() => toggleFlag(opt.flag, Boolean(opt.arg))}
                          className="font-mono font-semibold text-zinc-100 hover:text-emerald-300"
                          dir="ltr"
                        >
                          {opt.flag} {opt.arg}
                        </button>
                        {active && opt.arg && (
                          <input
                            value={selectedFlags[opt.flag]}
                            onChange={(e) =>
                              setSelectedFlags((prev) => ({ ...prev, [opt.flag]: e.target.value }))
                            }
                            placeholder={opt.arg}
                            dir="ltr"
                            className="w-28 rounded border border-zinc-700 bg-zinc-900 px-1.5 py-0.5 font-mono text-[11px] text-emerald-300"
                          />
                        )}
                      </div>
                      <p className="mt-1 text-[11px] text-zinc-400" dir="ltr">
                        {opt.description}
                      </p>
                    </div>
                  );
                })}
              </div>
            </div>
          ))}
        </div>
      </div>

      <CommandBox title={fa ? 'نصب تک‌خطی در Termux' : 'One-line Termux Install'} command={VC_INSTALL_CMD} />

      {doctor && (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
          <h3 className="text-sm font-semibold text-zinc-100">
            {fa ? 'وضعیت سرور (vc --doctor)' : 'Server Doctor'}
          </h3>
          <div className="grid gap-3 text-xs sm:grid-cols-2 lg:grid-cols-4 font-mono" dir="ltr">
            <div className="rounded-lg bg-zinc-950 p-3">
              <p className="text-zinc-500">FFmpeg</p>
              <p className="mt-1 truncate text-zinc-200">{doctor.ffmpegVersion || 'missing'}</p>
            </div>
            <div className="rounded-lg bg-zinc-950 p-3">
              <p className="text-zinc-500">OpenSSL</p>
              <p className="mt-1 truncate text-zinc-200">{doctor.opensslVersion || 'missing'}</p>
            </div>
            <div className="rounded-lg bg-zinc-950 p-3">
              <p className="text-zinc-500">CPU Cores</p>
              <p className="mt-1 text-emerald-400">{doctor.cores}</p>
            </div>
            <div className="rounded-lg bg-zinc-950 p-3">
              <p className="text-zinc-500">Runtime</p>
              <p className="mt-1 truncate text-zinc-200">{doctor.platform}</p>
            </div>
          </div>

          <div className="grid gap-4 md:grid-cols-2" dir="ltr">
            <div>
              <p className="mb-2 text-xs text-zinc-400">Encoders</p>
              <div className="flex flex-wrap gap-2">
                {Object.entries(doctor.encoders).map(([name, ok]) => (
                  <span key={name} className={`inline-flex items-center gap-1 font-mono text-[11px] ${ok ? 'text-emerald-400' : 'text-zinc-600'}`}>
                    {ok ? <CheckCircle2 className="h-3 w-3" /> : <XCircle className="h-3 w-3" />}
                    {name}
                  </span>
                ))}
              </div>
            </div>
            <div>
              <p className="mb-2 text-xs text-zinc-400">Filters</p>
              <div className="flex flex-wrap gap-2">
                {Object.entries(doctor.filters).map(([name, ok]) => (
                  <span key={name} className={`inline-flex items-center gap-1 font-mono text-[11px] ${ok ? 'text-emerald-400' : 'text-zinc-600'}`}>
                    {ok ? <CheckCircle2 className="h-3 w-3" /> : <XCircle className="h-3 w-3" />}
                    {name}
                  </span>
                ))}
              </div>
            </div>
          </div>
        </div>
      )}

      {manifest && manifest.releaseNotes.length > 0 && (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-3">
          <h3 className="text-sm font-semibold text-zinc-100">
            {fa ? 'تاریخچه نسخه‌ها (مستقیماً از vc.sh)' : 'Release Notes (parsed from vc.sh)'}
          </h3>
          <div className="space-y-3 max-h-72 overflow-y-auto pr-1 text-xs" dir="ltr">
            {manifest.releaseNotes.map((rn) => (
              <div key={rn.version} className="border-b border-zinc-800 pb-3 last:border-b-0">
                <p className="font-mono font-semibold text-emerald-400">v{rn.version}</p>
                <ul className="mt-1 list-disc space-y-1 pl-4 text-zinc-400">
                  {rn.lines.map((l, idx) => (
                    <li key={idx}>{l}</li>
                  ))}
                </ul>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
};
