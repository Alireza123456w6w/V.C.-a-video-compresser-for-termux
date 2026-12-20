import React, { useRef, useState } from 'react';
import { Lock, Unlock, Download, Loader2, ShieldCheck, AlertCircle, Trash2 } from 'lucide-react';
import { formatBytes } from '../shared/presets';
import { safeJson } from '../lib/api';

interface W6wOpenResult {
  info: {
    mode: string;
    flags: number;
    saltBytes: number;
    iterations: number;
    macValid: boolean;
    app: string;
    created: string;
    comment: string;
    count: number;
    entries: Array<{ index: number; kind: string; size: number; name: string }>;
  };
  items: Array<{ index: number; name: string; size: number; downloadUrl: string }>;
}

export const VaultView: React.FC<{ lang: 'fa' | 'en' }> = ({ lang }) => {
  const fa = lang === 'fa';
  const [tab, setTab] = useState<'pack' | 'open'>('pack');

  // Pack state
  const packInputRef = useRef<HTMLInputElement>(null);
  const [files, setFiles] = useState<File[]>([]);
  const [vaultName, setVaultName] = useState('backup');
  const [comment, setComment] = useState('');
  const [password, setPassword] = useState('');
  const [packBusy, setPackBusy] = useState(false);
  const [packError, setPackError] = useState<string | null>(null);
  const [packResult, setPackResult] = useState<{
    filename: string;
    downloadUrl: string;
    itemCount: number;
    outputSize: number;
    iterations: number;
  } | null>(null);

  // Open / Verify / Extract state
  const [vaultFile, setVaultFile] = useState<File | null>(null);
  const [openPassword, setOpenPassword] = useState('');
  const [openBusy, setOpenBusy] = useState(false);
  const [openError, setOpenError] = useState<string | null>(null);
  const [openResult, setOpenResult] = useState<W6wOpenResult | null>(null);

  const handlePack = async () => {
    if (files.length === 0 || !password) return;
    setPackBusy(true);
    setPackError(null);
    setPackResult(null);
    try {
      const fd = new FormData();
      for (const f of files) fd.append('files', f);
      fd.append('vaultName', vaultName);
      fd.append('comment', comment);
      fd.append('password', password);
      const res = await fetch('/api/w6w/pack', { method: 'POST', body: fd });
      const data = await safeJson<{ filename: string; itemCount: number; outputSize: number; iterations: number; downloadUrl: string }>(res, 'Pack failed', fa);
      setPackResult(data);
    } catch (err) {
      setPackError((err as Error).message);
    } finally {
      setPackBusy(false);
    }
  };

  const handleOpen = async () => {
    if (!vaultFile || !openPassword) return;
    setOpenBusy(true);
    setOpenError(null);
    setOpenResult(null);
    try {
      const fd = new FormData();
      fd.append('vault', vaultFile);
      fd.append('password', openPassword);
      const res = await fetch('/api/w6w/open', { method: 'POST', body: fd });
      const data = await safeJson<W6wOpenResult>(res, 'Open failed', fa);
      setOpenResult(data);
    } catch (err) {
      setOpenError((err as Error).message);
    } finally {
      setOpenBusy(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex items-center gap-1 rounded-lg bg-zinc-900 p-1 w-fit border border-zinc-800">
        <button
          type="button"
          onClick={() => setTab('pack')}
          className={`inline-flex items-center gap-2 rounded-md px-4 py-2 text-xs font-medium transition ${
            tab === 'pack' ? 'bg-zinc-800 text-emerald-300' : 'text-zinc-400 hover:text-zinc-200'
          }`}
        >
          <Lock className="h-3.5 w-3.5" />
          {fa ? 'ساخت گاوصندوق (.w6w Pack)' : 'Pack Vault'}
        </button>
        <button
          type="button"
          onClick={() => setTab('open')}
          className={`inline-flex items-center gap-2 rounded-md px-4 py-2 text-xs font-medium transition ${
            tab === 'open' ? 'bg-zinc-800 text-emerald-300' : 'text-zinc-400 hover:text-zinc-200'
          }`}
        >
          <Unlock className="h-3.5 w-3.5" />
          {fa ? 'باز کردن، بررسی و استخراج' : 'Verify & Extract'}
        </button>
      </div>

      {tab === 'pack' ? (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
          <div>
            <h2 className="text-sm font-semibold text-zinc-100">
              {fa ? 'ساخت فایل رمزگذاری‌شده W6W1 (سازگار با vc.sh 3.8.1+)' : 'Create W6W1 Encrypted Vault'}
            </h2>
            <p className="mt-1 text-xs text-zinc-400">
              {fa
                ? 'با استاندارد دقیق vc.sh رمزگذاری می‌شود: AES-256-CBC + PBKDF2-HMAC-SHA256 (۶۰۰,۰۰۰ دور، salt ۱۶ بایتی) + امضای HMAC-SHA256.'
                : 'Byte-compatible with Termux vc.sh v3.8.1+: AES-256-CBC, PBKDF2-HMAC-SHA256 (600k rounds, 16-byte salt), Encrypt-then-MAC.'}
            </p>
          </div>

          <input
            ref={packInputRef}
            type="file"
            multiple
            className="hidden"
            onChange={(e) => {
              if (e.target.files) setFiles((prev) => [...prev, ...Array.from(e.target.files!)]);
              e.target.value = '';
            }}
          />
          <button
            type="button"
            onClick={() => packInputRef.current?.click()}
            className="rounded-lg border border-dashed border-zinc-700 bg-zinc-950 px-4 py-5 text-sm text-zinc-300 w-full hover:border-emerald-500/50"
          >
            {fa ? 'برای افزودن فایل‌های ویدیو، عکس، متن، زیرنویس یا صدا کلیک کنید' : 'Click to add any files (video, image, subtitle, audio, text)'}
          </button>

          {files.length > 0 && (
            <div className="divide-y divide-zinc-800 rounded-lg border border-zinc-800 bg-zinc-950">
              {files.map((f, i) => (
                <div key={`${f.name}-${i}`} className="flex items-center justify-between px-3 py-2 text-xs">
                  <span className="truncate text-zinc-200">{f.name}</span>
                  <div className="flex items-center gap-3 font-mono text-zinc-500" dir="ltr">
                    <span>{formatBytes(f.size)}</span>
                    <button type="button" onClick={() => setFiles((prev) => prev.filter((_, idx) => idx !== i))} className="hover:text-red-400">
                      <Trash2 className="h-3.5 w-3.5" />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}

          <div className="grid gap-4 sm:grid-cols-3 text-xs">
            <label className="space-y-1">
              <span className="text-zinc-400">{fa ? 'نام فایل خروجی' : 'Vault Name'}</span>
              <input value={vaultName} onChange={(e) => setVaultName(e.target.value)} dir="ltr" className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 font-mono text-sm text-zinc-100" />
            </label>
            <label className="space-y-1">
              <span className="text-zinc-400">{fa ? 'رمز عبور' : 'Password'}</span>
              <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} dir="ltr" className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100" />
            </label>
            <label className="space-y-1">
              <span className="text-zinc-400">{fa ? 'یادداشت (اختیاری)' : 'Comment (optional)'}</span>
              <input value={comment} onChange={(e) => setComment(e.target.value)} className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100" />
            </label>
          </div>

          <button
            type="button"
            disabled={files.length === 0 || !password || packBusy}
            onClick={handlePack}
            className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-5 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
          >
            {packBusy ? <Loader2 className="h-4 w-4 animate-spin" /> : <Lock className="h-4 w-4" />}
            {fa ? 'رمزگذاری و ساخت .w6w' : 'Encrypt & Pack .w6w'}
          </button>

          {packError && (
            <div className="flex items-center gap-2 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-300">
              <AlertCircle className="h-4 w-4 shrink-0" />
              <span>{packError}</span>
            </div>
          )}

          {packResult && (
            <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-4">
              <div className="text-xs">
                <p className="font-semibold text-emerald-300">{packResult.filename}</p>
                <p className="font-mono text-zinc-400" dir="ltr">
                  {packResult.itemCount} items · {formatBytes(packResult.outputSize)} · {packResult.iterations.toLocaleString()} PBKDF2 rounds
                </p>
              </div>
              <a
                href={packResult.downloadUrl}
                className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-4 py-2 text-xs font-semibold text-zinc-950 hover:bg-emerald-400"
              >
                <Download className="h-4 w-4" />
                {fa ? 'دانلود .w6w' : 'Download .w6w'}
              </a>
            </div>
          )}
        </div>
      ) : (
        <div className="rounded-xl border border-zinc-800 bg-zinc-900/60 p-5 space-y-4">
          <h2 className="text-sm font-semibold text-zinc-100">
            {fa ? 'باز کردن و تایید اصالت فایل .w6w' : 'Verify & Extract .w6w Vault'}
          </h2>
          <div className="grid gap-4 sm:grid-cols-2 text-xs">
            <label className="space-y-1">
              <span className="text-zinc-400">{fa ? 'فایل .w6w' : '.w6w File'}</span>
              <input
                type="file"
                accept=".w6w"
                onChange={(e) => {
                  setVaultFile(e.target.files?.[0] ?? null);
                  setOpenResult(null);
                  setOpenError(null);
                }}
                className="block w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-zinc-200"
              />
            </label>
            <label className="space-y-1">
              <span className="text-zinc-400">{fa ? 'رمز عبور یا Device Key' : 'Password or Device Key'}</span>
              <input
                type="password"
                value={openPassword}
                onChange={(e) => setOpenPassword(e.target.value)}
                dir="ltr"
                className="w-full rounded-lg border border-zinc-700 bg-zinc-950 px-3 py-2 text-sm text-zinc-100"
              />
            </label>
          </div>

          <button
            type="button"
            disabled={!vaultFile || !openPassword || openBusy}
            onClick={handleOpen}
            className="inline-flex items-center gap-2 rounded-lg bg-emerald-500 px-5 py-2.5 text-sm font-semibold text-zinc-950 hover:bg-emerald-400 disabled:opacity-40"
          >
            {openBusy ? <Loader2 className="h-4 w-4 animate-spin" /> : <ShieldCheck className="h-4 w-4" />}
            {fa ? 'تایید HMAC و استخراج محتوا' : 'Verify HMAC & Open'}
          </button>

          {openError && (
            <div className="flex items-center gap-2 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-300">
              <AlertCircle className="h-4 w-4 shrink-0" />
              <span>{openError}</span>
            </div>
          )}

          {openResult && (
            <div className="space-y-3 rounded-lg border border-emerald-500/30 bg-zinc-950 p-4">
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                <span className="inline-flex items-center gap-1.5 font-semibold text-emerald-400">
                  <ShieldCheck className="h-4 w-4" />
                  {fa ? 'امضای HMAC-SHA256 معتبر است' : 'HMAC-SHA256 Integrity Verified'}
                </span>
                <span className="font-mono text-zinc-500" dir="ltr">
                  {openResult.info.app} · salt {openResult.info.saltBytes}B · {openResult.info.iterations.toLocaleString()} rounds
                </span>
              </div>
              {openResult.info.comment && (
                <p className="text-xs text-zinc-300">{openResult.info.comment}</p>
              )}
              <div className="divide-y divide-zinc-800 rounded-lg border border-zinc-800">
                {openResult.items.map((it) => (
                  <div key={it.index} className="flex items-center justify-between px-3 py-2.5 text-xs">
                    <span className="truncate text-zinc-200">{it.name}</span>
                    <div className="flex items-center gap-3 font-mono" dir="ltr">
                      <span className="text-zinc-500">{formatBytes(it.size)}</span>
                      <a href={it.downloadUrl} className="font-sans text-emerald-400 hover:underline">
                        {fa ? 'دانلود' : 'Extract'}
                      </a>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
};
