import React, { useState } from 'react';
import { Copy, Check, Terminal } from 'lucide-react';

interface CommandBoxProps {
  title?: string;
  command: string;
}

export const CommandBox: React.FC<CommandBoxProps> = ({ title, command }) => {
  const [copied, setCopied] = useState(false);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(command);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      // Clipboard API unavailable
    }
  };

  return (
    <div className="min-w-0 max-w-full overflow-hidden rounded-xl border border-zinc-800 bg-zinc-950 p-3">
      {title && (
        <div className="mb-2 flex items-center justify-between gap-2 min-w-0">
          <span className="flex min-w-0 items-center gap-1.5 text-xs font-medium text-zinc-400">
            <Terminal className="h-3.5 w-3.5 shrink-0 text-emerald-400" />
            <span className="truncate">{title}</span>
          </span>
          <button
            type="button"
            onClick={handleCopy}
            className="inline-flex shrink-0 items-center gap-1 rounded-md border border-zinc-700 bg-zinc-900 px-2 py-1 text-xs text-zinc-300 transition hover:border-emerald-500/50 hover:text-emerald-300"
          >
            {copied ? <Check className="h-3 w-3 text-emerald-400" /> : <Copy className="h-3 w-3" />}
            {copied ? 'Copied' : 'Copy'}
          </button>
        </div>
      )}
      <div className="flex min-w-0 items-center gap-2">
        <pre
          dir="ltr"
          className="w-0 min-w-0 flex-1 overflow-x-auto rounded-lg bg-zinc-900/90 px-3 py-2 font-mono text-xs text-emerald-300"
        >
          {command}
        </pre>
        {!title && (
          <button
            type="button"
            onClick={handleCopy}
            className="shrink-0 rounded-lg border border-zinc-700 bg-zinc-900 p-2 text-zinc-300 transition hover:border-emerald-500/50 hover:text-emerald-300"
            aria-label="Copy command"
          >
            {copied ? <Check className="h-4 w-4 text-emerald-400" /> : <Copy className="h-4 w-4" />}
          </button>
        )}
      </div>
    </div>
  );
};
