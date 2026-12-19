// Pure browser subtitle encoding detector & converter
// Mirrors VidCompress (vc.sh v3.5.1/3.5.2) support for UTF-8, UTF-16, Windows-1250..1258, 874.

export interface DecodedSubtitle {
  detectedEncoding: string;
  text: string;
  normalizedPersian: boolean;
}

function countReplacementChars(s: string): number {
  let count = 0;
  for (let i = 0; i < s.length; i++) {
    if (s.charCodeAt(i) === 0xfffd) count++;
  }
  return count;
}

export function normalizePersianChars(text: string): string {
  // Arabic yeh (U+064A) -> Persian yeh (U+06CC), Arabic kaf (U+0643) -> Persian kaf (U+06A9)
  return text.replace(/\u064a/g, '\u06cc').replace(/\u0643/g, '\u06a9');
}

export function decodeSubtitleBytes(
  bytes: Uint8Array,
  requestedEncoding: string,
  fixPersianChars = true
): DecodedSubtitle {
  let encoding = requestedEncoding;

  if (encoding === 'auto') {
    if (bytes.length >= 3 && bytes[0] === 0xef && bytes[1] === 0xbb && bytes[2] === 0xbf) {
      encoding = 'utf-8';
    } else if (bytes.length >= 2 && bytes[0] === 0xff && bytes[1] === 0xfe) {
      encoding = 'utf-16le';
    } else if (bytes.length >= 2 && bytes[0] === 0xfe && bytes[1] === 0xff) {
      encoding = 'utf-16be';
    } else {
      try {
        const strictUtf8 = new TextDecoder('utf-8', { fatal: true });
        strictUtf8.decode(bytes);
        encoding = 'utf-8';
      } catch {
        // Non-UTF-8 single-byte subtitle: default to Windows-1256 (common for Persian/Arabic SRT)
        encoding = 'windows-1256';
      }
    }
  }

  let text: string;
  try {
    const decoder = new TextDecoder(encoding, { fatal: false });
    text = decoder.decode(bytes);
  } catch {
    const fallback = new TextDecoder('utf-8', { fatal: false });
    text = fallback.decode(bytes);
    encoding = 'utf-8';
  }

  // Strip leading BOM if present
  if (text.charCodeAt(0) === 0xfeff) {
    text = text.slice(1);
  }

  // Normalize line endings to LF
  text = text.replace(/\r\n/g, '\n').replace(/\r/g, '\n');

  let normalizedPersian = false;
  if (fixPersianChars) {
    const next = normalizePersianChars(text);
    normalizedPersian = next !== text;
    text = next;
  }

  if (requestedEncoding === 'auto' && encoding === 'utf-8' && countReplacementChars(text) > 0) {
    const win1256 = new TextDecoder('windows-1256').decode(bytes).replace(/\r\n/g, '\n');
    return {
      detectedEncoding: 'windows-1256',
      text: fixPersianChars ? normalizePersianChars(win1256) : win1256,
      normalizedPersian: fixPersianChars && normalizePersianChars(win1256) !== win1256,
    };
  }

  return { detectedEncoding: encoding, text, normalizedPersian };
}
