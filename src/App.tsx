import React, { useEffect, useState } from 'react';
import {
  Film,
  Gauge,
  Wrench,
  Subtitles,
  Eraser,
  Sparkles,
  Focus,
  LayoutGrid,
  Lock,
  Terminal,
  Menu,
  X,
} from 'lucide-react';
import { VC_VERSION } from './shared/presets';
import { CompressView } from './components/CompressView';
import { SpeedLabView } from './components/SpeedLabView';
import { RepairView } from './components/RepairView';
import { SubtitlesView } from './components/SubtitlesView';
import { DelogoView } from './components/DelogoView';
import { EnhanceView } from './components/EnhanceView';
import { StabilizeView } from './components/StabilizeView';
import { ToolsView } from './components/ToolsView';
import { VaultView } from './components/VaultView';
import { TermuxBuilderView, type VcManifest } from './components/TermuxBuilderView';

type TabId =
  | 'compress'
  | 'speedlab'
  | 'repair'
  | 'subtitles'
  | 'delogo'
  | 'enhance'
  | 'stabilize'
  | 'tools'
  | 'vault'
  | 'termux';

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

export function App() {
  const [lang, setLang] = useState<'fa' | 'en'>('fa');
  const [tab, setTab] = useState<TabId>('compress');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [doctor, setDoctor] = useState<DoctorInfo | null>(null);
  const [manifest, setManifest] = useState<VcManifest | null>(null);
  const [staticMode, setStaticMode] = useState<boolean>(import.meta.env.VITE_STATIC_MODE === 'true');
  const [presetOverride, setPresetOverride] = useState<string | null>(null);

  useEffect(() => {
    document.documentElement.dir = lang === 'fa' ? 'rtl' : 'ltr';
    document.documentElement.lang = lang;
  }, [lang]);

  useEffect(() => {
    const forceStatic = import.meta.env.VITE_STATIC_MODE === 'true';

    const loadStaticManifest = () => {
      fetch('./vc-manifest.json')
        .then((r) => (r.ok ? r.json() : null))
        .then((data) => {
          if (data) setManifest(data);
        })
        .catch(() => undefined);
    };

    if (forceStatic) {
      setStaticMode(true);
      loadStaticManifest();
      return;
    }

    fetch('/api/doctor')
      .then((r) => (r.ok ? r.json() : null))
      .then((data) => {
        if (data) {
          setDoctor(data);
          setStaticMode(false);
        } else {
          setStaticMode(true);
        }
      })
      .catch(() => {
        setStaticMode(true);
      });

    fetch('/api/vc-manifest')
      .then((r) => (r.ok ? r.json() : null))
      .then((data) => {
        if (data) setManifest(data);
        else loadStaticManifest();
      })
      .catch(() => {
        loadStaticManifest();
      });
  }, []);

  const fa = lang === 'fa';
  const version = manifest?.version ?? doctor?.version ?? VC_VERSION;

  const nav: Array<{ id: TabId; label: string; icon: React.ComponentType<{ className?: string }> }> = [
    { id: 'compress', label: fa ? 'فشرده‌سازی موازی' : 'Compress Queue', icon: Film },
    { id: 'speedlab', label: fa ? 'آزمایش سرعت' : 'Speed Lab', icon: Gauge },
    { id: 'repair', label: fa ? 'تعمیر و Repair Lab' : 'Repair & Sync', icon: Wrench },
    { id: 'subtitles', label: fa ? 'استودیو زیرنویس' : 'Subtitle Studio', icon: Subtitles },
    { id: 'delogo', label: fa ? 'حذف لوگو' : 'Logo Remover', icon: Eraser },
    { id: 'enhance', label: fa ? 'بهبود کیفیت' : 'Enhancer', icon: Sparkles },
    { id: 'stabilize', label: fa ? 'تثبیت قاب' : 'Frame Stabilizer', icon: Focus },
    { id: 'tools', label: fa ? 'ابزارهای رسانه' : 'Media Tools', icon: LayoutGrid },
    { id: 'vault', label: fa ? 'گاوصندوق .w6w' : '.w6w Vault', icon: Lock },
    { id: 'termux', label: fa ? 'نسخه جدید و CLI' : 'Auto-Sync & CLI', icon: Terminal },
  ];

  const activeLabel = nav.find((n) => n.id === tab)?.label ?? '';

  const sidebarContent = (
    <div className="flex h-full flex-col">
      <div className="flex items-center justify-between border-b border-zinc-800/80 px-4 py-4">
        <div className="flex items-center gap-2.5">
          <span className="flex h-8 w-8 items-center justify-center rounded-lg bg-emerald-500 font-mono text-xs font-bold text-zinc-950">
            vc
          </span>
          <span className="text-sm font-bold tracking-tight text-zinc-100 whitespace-nowrap">
            VidCompress
          </span>
        </div>
        <button
          type="button"
          onClick={() => setDrawerOpen(false)}
          className="rounded-lg p-1 text-zinc-400 lg:hidden"
          aria-label="Close menu"
        >
          <X className="h-4 w-4" />
        </button>
      </div>

      <nav className="flex-1 space-y-1 overflow-y-auto p-3">
        {nav.map(({ id, label, icon: Icon }) => (
          <button
            key={id}
            type="button"
            onClick={() => {
              setTab(id);
              setDrawerOpen(false);
            }}
            className={`flex w-full items-center gap-2.5 rounded-lg px-3 py-2 text-xs font-medium whitespace-nowrap transition ${
              tab === id
                ? 'bg-emerald-500/15 text-emerald-300'
                : 'text-zinc-400 hover:bg-zinc-900 hover:text-zinc-100'
            }`}
          >
            <Icon className="h-4 w-4 shrink-0" />
            <span className="truncate">{label}</span>
          </button>
        ))}
      </nav>

      <div className="border-t border-zinc-800/80 px-4 py-3 text-[11px] font-mono text-zinc-500" dir="ltr">
        v{version} · {staticMode ? 'GitHub Pages' : `${doctor?.cores ?? 1} cores`}
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen w-full max-w-full overflow-x-hidden bg-zinc-950 text-zinc-100">
      {/* Desktop Sidebar */}
      <aside className="hidden w-60 shrink-0 border-e border-zinc-800/80 bg-zinc-950 lg:block sticky top-0 h-screen">
        {sidebarContent}
      </aside>

      {/* Mobile Drawer */}
      {drawerOpen && (
        <div className="fixed inset-0 z-40 flex lg:hidden">
          <div className="w-64 border-e border-zinc-800 bg-zinc-950 shadow-2xl">{sidebarContent}</div>
          <div className="flex-1 bg-black/60" onClick={() => setDrawerOpen(false)} />
        </div>
      )}

      {/* Main Column */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-20 flex items-center justify-between gap-4 border-b border-zinc-800/80 bg-zinc-950/90 px-4 py-3 backdrop-blur sm:px-6">
          <div className="flex items-center gap-3 min-w-0">
            <button
              type="button"
              onClick={() => setDrawerOpen(true)}
              className="rounded-lg border border-zinc-800 p-1.5 text-zinc-300 lg:hidden"
              aria-label="Open menu"
            >
              <Menu className="h-4 w-4" />
            </button>
            <h1 className="truncate text-sm font-semibold text-zinc-100">{activeLabel}</h1>
          </div>

          <button
            type="button"
            onClick={() => setLang((l) => (l === 'fa' ? 'en' : 'fa'))}
            className="shrink-0 whitespace-nowrap rounded-lg border border-zinc-700 bg-zinc-900 px-3 py-1.5 text-xs font-medium text-zinc-200 transition hover:border-emerald-500/50"
          >
            {fa ? 'EN' : 'فارسی'}
          </button>
        </header>

        <main className="mx-auto w-full min-w-0 max-w-6xl flex-1 overflow-x-hidden px-4 py-6 sm:px-6">
          {staticMode && (
            <div className="mb-5 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-amber-500/30 bg-amber-500/10 px-4 py-3 text-xs text-amber-200">
              <span>
                {fa
                  ? 'نسخه استاتیک GitHub Pages فعال است: ابزارهای سمت مرورگر (تبدیل زیرنویس، سازنده دستور CLI، مقایسه پریست‌ها و بارگذاری vc.sh جدید) کامل کار می‌کنند؛ برای پردازش واقعی FFmpeg از دستور ترموکس یا نسخه سروری استفاده کنید.'
                  : 'Running in static GitHub Pages mode: browser tools (Subtitle encoding converter, auto-parsed CLI builder, preset selector, and vc.sh loader) work directly; for real FFmpeg processing use the Termux command or server deployment.'}
              </span>
              {tab !== 'termux' && (
                <button
                  type="button"
                  onClick={() => setTab('termux')}
                  className="shrink-0 whitespace-nowrap rounded-lg border border-amber-400/40 bg-amber-500/20 px-3 py-1 font-medium text-amber-100 hover:bg-amber-500/30"
                >
                  {fa ? 'باز کردن سازنده CLI' : 'Open CLI Builder'}
                </button>
              )}
            </div>
          )}
          {tab === 'compress' && (
            <CompressView
              lang={lang}
              encoders={doctor?.encoders ?? {}}
              serverCores={doctor?.cores ?? 4}
              customPresets={manifest?.presets as any}
              selectedPresetOverride={presetOverride}
              onPresetApplied={() => setPresetOverride(null)}
            />
          )}
          {tab === 'speedlab' && (
            <SpeedLabView
              lang={lang}
              onApplyPreset={(preset) => {
                setPresetOverride(preset);
                setTab('compress');
              }}
            />
          )}
          {tab === 'repair' && <RepairView lang={lang} />}
          {tab === 'subtitles' && <SubtitlesView lang={lang} />}
          {tab === 'delogo' && <DelogoView lang={lang} />}
          {tab === 'enhance' && <EnhanceView lang={lang} />}
          {tab === 'stabilize' && <StabilizeView lang={lang} />}
          {tab === 'tools' && <ToolsView lang={lang} />}
          {tab === 'vault' && <VaultView lang={lang} />}
          {tab === 'termux' && (
            <TermuxBuilderView
              lang={lang}
              doctor={doctor}
              manifest={manifest}
              staticMode={staticMode}
              onManifestUpdated={(next) => {
                setManifest(next);
                setDoctor((prev) => (prev ? { ...prev, version: next.version } : prev));
              }}
            />
          )}
        </main>
      </div>
    </div>
  );
}

export default App;
