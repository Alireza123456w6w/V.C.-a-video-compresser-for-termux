import React, { useRef, useState } from 'react';
import { Upload, Film, X } from 'lucide-react';
import { formatBytes } from '../shared/presets';

interface DropZoneProps {
  file: File | null;
  onFileChange: (file: File | null) => void;
  accept?: string;
  label: string;
  hint?: string;
  compact?: boolean;
}

export const DropZone: React.FC<DropZoneProps> = ({
  file,
  onFileChange,
  accept = 'video/*,.mkv,.avi,.mov,.wmv,.flv,.ts,.m2ts,.webm,.3gp',
  label,
  hint,
  compact = false,
}) => {
  const inputRef = useRef<HTMLInputElement>(null);
  const [dragging, setDragging] = useState(false);

  const handleDrop = (e: React.DragEvent) => {
    e.preventDefault();
    setDragging(false);
    const dropped = e.dataTransfer.files?.[0];
    if (dropped) onFileChange(dropped);
  };

  if (file) {
    return (
      <div className="flex items-center justify-between gap-3 rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3">
        <div className="flex min-w-0 items-center gap-3">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-emerald-500/20 text-emerald-400">
            <Film className="h-4 w-4" />
          </div>
          <div className="min-w-0">
            <p className="truncate text-sm font-medium text-zinc-100">{file.name}</p>
            <p className="text-xs text-zinc-400" dir="ltr">
              {formatBytes(file.size)}
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={() => onFileChange(null)}
          className="rounded-lg p-1.5 text-zinc-400 transition hover:bg-zinc-800 hover:text-zinc-100"
          aria-label="Remove file"
        >
          <X className="h-4 w-4" />
        </button>
      </div>
    );
  }

  return (
    <div
      onDragOver={(e) => {
        e.preventDefault();
        setDragging(true);
      }}
      onDragLeave={() => setDragging(false)}
      onDrop={handleDrop}
      onClick={() => inputRef.current?.click()}
      className={`cursor-pointer rounded-xl border-2 border-dashed transition ${
        compact ? 'p-4' : 'p-8'
      } text-center ${
        dragging
          ? 'border-emerald-400 bg-emerald-500/10'
          : 'border-zinc-700 bg-zinc-900/60 hover:border-zinc-500 hover:bg-zinc-900'
      }`}
    >
      <input
        ref={inputRef}
        type="file"
        accept={accept}
        className="hidden"
        onChange={(e) => {
          const picked = e.target.files?.[0];
          if (picked) onFileChange(picked);
          e.target.value = '';
        }}
      />
      <div className="mx-auto mb-2 flex h-10 w-10 items-center justify-center rounded-full bg-zinc-800 text-emerald-400">
        <Upload className="h-5 w-5" />
      </div>
      <p className="text-sm font-medium text-zinc-200">{label}</p>
      {hint && <p className="mt-1 text-xs text-zinc-500">{hint}</p>}
    </div>
  );
};
