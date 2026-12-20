export async function safeJson<T = Record<string, unknown>>(
  res: Response,
  fallbackMsg = 'Request failed',
  fa = true
): Promise<T> {
  const ct = (res.headers.get('content-type') || '').toLowerCase();

  if (!ct.includes('application/json')) {
    if (res.status === 413) {
      throw new Error(
        fa
          ? 'حجم فایل بیشتر از محدودیت آپلود سرور یا پروکسی است.'
          : 'File size exceeds the server or proxy upload limit.'
      );
    }
    if (res.status === 404 || res.status === 405) {
      throw new Error(
        fa
          ? 'بک‌اند پردازش FFmpeg در این آدرس فعال نیست (نسخه استاتیک). از دستور ترموکس یا نسخه سروری استفاده کنید.'
          : 'FFmpeg backend is not available here (static mode). Use the Termux command or server deployment.'
      );
    }
    if (res.status >= 500) {
      throw new Error(
        fa
          ? `سرور موقتاً در دسترس نیست (HTTP ${res.status}). لحظه‌ای دیگر دوباره امتحان کنید.`
          : `Server temporarily unavailable (HTTP ${res.status}). Please retry in a moment.`
      );
    }
    throw new Error(
      fa
        ? `پاسخ نامعتبر از سرور دریافت شد (HTTP ${res.status}). لطفاً از فعال بودن بک‌اند مطمئن شوید.`
        : `Unexpected non-JSON response from server (HTTP ${res.status}). Ensure the backend is running.`
    );
  }

  let data: Record<string, unknown>;
  try {
    data = (await res.json()) as Record<string, unknown>;
  } catch {
    throw new Error(
      fa ? 'خواندن پاسخ سرور ناموفق بود.' : 'Failed to parse server JSON response.'
    );
  }

  if (!res.ok) {
    throw new Error(typeof data.error === 'string' && data.error ? data.error : fallbackMsg);
  }

  return data as T;
}
