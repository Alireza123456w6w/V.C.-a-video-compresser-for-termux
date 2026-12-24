<a name="english"></a>

<div align="center">

# 🎬 VidCompress (`vc`)

**A powerful, phone-first video toolkit for Termux — powered by FFmpeg.**

Compress, repair, subtitle, stabilize, inspect and organize videos directly on Android.

![Version](https://img.shields.io/badge/version-3.9.2-blue)
![Shell](https://img.shields.io/badge/shell-bash-4EAA25)
![Platform](https://img.shields.io/badge/platform-Termux%20%2F%20Android-brightgreen)
![Engine](https://img.shields.io/badge/engine-ffmpeg-007808)

**English** · [فارسی](#persian) · [Changelog](CHANGELOG.md)

</div>

---

## ✨ Highlights

- 📉 **Smart compression:** ready-made H.264, H.265, AV1, VP9 and hardware-oriented presets; CRF and target-size workflows; batch and parallel processing.
- 🛠️ **Repair & Sync Center:** diagnose and repair playback, timestamp and audio/video synchronization problems, including TV and USB-player compatibility.
- 💬 **Subtitle Studio:** embed, burn, extract, remove and inspect subtitle tracks. Handles many Persian/Arabic Windows-1256 and UTF-16 subtitle files.
- 🧼 **Logo / watermark tools:** detect and remove fixed or moving logos, with preview and editable detection regions.
- ✨ **Enhancer:** analyze and improve pictures and videos, with classic filters or optional Real-ESRGAN ncnn AI models.
- 🤖 **AI upscaling:** download and build Real-ESRGAN ncnn automatically, with lite, standard and art models.
- 🎯 **Frame Stabilizer (new in 3.6.0):** detect and track a four-sided frame — such as a monitor, phone screen or sheet of paper — then crop, lock, isolate or stabilize it.
- 🎞️ **Media tools:** frame extraction, GIF creation, audio extraction and thumbnail/contact sheets.
- ⚡ **Speed Lab & Auto-Tune:** benchmark presets and CPU configurations on your own device.
- 🔐 **`.w6w` encrypted vault:** package and manage videos, pictures, audio, text, scripts and subtitles with integrity and manifest validation.
- 🧪 **Built-in self-test:** run quick, full or AI self-tests, including process-group timeout protection.
- 📱 **Designed for phones:** grouped, adaptive menus, an AI center, video finder, folder browser and animated progress display.
- 🧾 **Log Center:** collect diagnostics, copy or save a report, share logs and review recorded warnings and errors.

## 📦 Installation (Termux)

> Install Termux from F-Droid or the official GitHub releases. The old Play Store build is outdated.

### One-line installation

```bash
curl -fsSL https://raw.githubusercontent.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux/main/install.sh | bash
```

Then run:

```bash
vc --setup
vc --doctor
vc --selftest
vc
```

### Manual installation

```bash
pkg update && pkg upgrade -y
pkg install -y git ffmpeg
termux-setup-storage

git clone https://github.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux.git
cd V.C.-a-video-compresser-for-termux

bash vc.sh --install
vc --setup
vc --selftest
```

To update an existing installation, use the repository's one-line installer again. Check the script and installer instructions before running commands if you have customized your installation.

## 🚀 Quick start

```bash
vc                                  # open the interactive menu
vc -y -p balanced movie.mp4         # compress using the balanced preset
vc -y -p target -t 95 movie.mp4     # target an approximate 95 MB output
vc -y --srt auto movie.mp4          # embed a matching subtitle
vc --repair movie.mkv               # diagnose/repair a video
vc --frames movie.mp4 -S 1:30 -E 1:40
vc --delogo movie.mp4               # detect and remove a logo
vc --frame-stab crop screen.mp4     # straighten and stabilize a frame
vc --enhance --enhance-preset restore old.jpg
vc --ai-status
vc --enhance-preset ai photo.jpg
vc --selftest ai
vc --selftest full                  # run the full self-test
```

## 🎯 Frame Stabilizer — new in 3.6.0

Frame Stabilizer can find a four-sided object in a video and track its corners over time. Typical subjects include a TV or monitor screen, a phone display, a sheet of paper or a picture frame.

| Mode | Purpose |
|---|---|
| `crop` | Crop to the detected frame, correct its perspective and keep its content steady. |
| `lock` | Keep the detected frame in a fixed position while the surrounding scene moves. |
| `isolate` | Keep the frame's content and make the outside area black or transparent. |
| `inplace` | Stabilize the frame along its own path while retaining the surrounding image. |
| `global` | Stabilize the whole image without detecting a frame. |

### Examples

```bash
vc --frame-stab crop tv_clip.mp4
vc --frame-stab lock phone.mp4
vc --frame-stab isolate phone.mp4
vc --frame-stab global shaky_clip.mp4
vc --frame-detect clip.mp4
```

For difficult footage, specify the four corners manually:

```bash
vc --frame-stab crop \
  --frame-corners "20%,15% 80%,15% 80%,85% 20%,85%" \
  clip.mp4
```

Useful options documented by the script include:

- `--frame-bg black|alpha`
- `--frame-corners "x,y x,y x,y x,y"`
- `--frame-pick N`
- `--frame-detect`
- `--frame-smooth S`
- `--frame-inset P`
- `--frame-aspect W:H`
- `--frame-detail low|normal|high`
- `--frame-preview`

Transparent output is supported for the `lock` and `isolate` modes through the alpha background option. The script documents WebM/VP9 for this output. Tracking uses sub-pixel edge tracking and does not require a GPU or Python.

## 🧰 Main feature areas

### Enhancer

```bash
vc --enhance --enhance-preset restore photo.jpg
vc --enhance --enhance-preset upscale video.mp4
vc --enhance --enhance-scale 1080p --enhance-level 2 picture.jpg
vc --enhance-analyze movie.mp4
```

Enhancement presets are `auto`, `restore`, `upscale`, `crisp` and `clean`. Use `--enhance-level 1-3` to control processing strength and `--enhance-analyze` to preview the planned processing without writing output. Real-ESRGAN ncnn AI models are downloaded and built on demand; the classic enhancer remains available when AI support is not installed.

The enhancer first measures noise, blocking, softness, brightness and color, then applies only the needed stages: deblock, denoise, deband, enlarge, detail/CAS, tone/color and grain.

Available controls:

| Option | Values |
|---|---|
| `--enhance-preset` | `auto`, `restore`, `upscale`, `crisp`, `clean`, `ai` |
| `--enhance-level` | `1` gentle, `2` normal, `3` strong |
| `--enhance-scale` | `auto`, `none`, `2x`, `3x`, `4x`, `1080p`, `2160p`, or `1920x1080` |
| `--enhance-denoise` / `--enhance-deblock` | `auto`, `off`, `1`, `2`, `3` |
| `--enhance-sharpen` | `auto`, `off`, or `0.1`–`0.85` |
| `--enhance-color` / `--enhance-grain` | `auto`, `on`, `off` |
| `--enhance-fps` | Interpolate video to the requested frame rate |
| `--enhance-format` | `same`, `png`, `jpg`, `webp` for image output |
| `--enhance-engine` | `auto`, `classic`, `ai` |

### AI upscaling

```bash
vc --ai-status
vc --ai-install
vc --ai-model lite
vc --enhance --enhance-preset ai photo.jpg
vc --enhance --enhance-preset ai --enhance-scale 4x video.mp4
vc --enhance --enhance-engine ai --enhance-ai-limit 90 video.mp4
vc --selftest ai
```

The built-in AI engine uses open-source Real-ESRGAN through ncnn and runs on the phone CPU. It downloads and builds its engine and selected model the first time; no GPU is required.

| Model | Size | Intended use |
|---|---:|---|
| `lite` | 2.4 MB | Default; fast general-purpose upscaling |
| `standard` | 33 MB | Highest quality general-purpose upscaling; slower |
| `art` | 9 MB | Drawings and anime |

Use `--ai-tile` to control tile size for memory-constrained phones and `--ai-threads` to control CPU threads. `--enhance-ai-limit` sets the maximum estimated AI video processing time. `--enhance-ai-max` limits the number of frames sent through the AI video path.

### Compression

VidCompress includes presets such as `balanced`, `quality`, `small`, `tiny`, `social`, `compat`, `fast`, `turbo`, `target`, `hardware`, `av1` and `web`.

Common options:

| Option | Description |
|---|---|
| `-p PRESET` | Select a compression preset. |
| `-t MB` | Set an approximate target size in MB. |
| `-c CRF` | Set constant-quality level. Lower values generally mean higher quality and larger files. |
| `-r PIXELS` | Set the maximum short-side resolution. |
| `-f FPS` | Set the maximum frame rate. |
| `-k CODEC` | Select a codec. |
| `-a AUDIO` | Copy, remove or set the audio bitrate. |
| `-o DIR` | Choose the output directory. |
| `-j N` | Set the number of parallel jobs. |
| `-y` | Run without the interactive menu. |
| `--format FMT` | Select an output container. |
| `--resume` | Skip outputs that are already complete. |
| `--no-deint` | Disable automatic deinterlacing. |
| `--autocrop` | Remove detected black bars. |

Supported input containers include MP4, MKV, MOV, MPEG/VOB/TS/M2TS, WMV/ASF, FLV, RM/RMVB, OGV, MXF, DV, 3GP and raw H.264/H.265 where the installed FFmpeg build can decode them.

Supported output containers documented by the project include MP4, MKV, WebM, MOV, AVI and TS. Actual codec availability depends on the installed FFmpeg build.

### Subtitle Studio

Open it with:

```bash
vc --sub
```

The subtitle tools support soft embedding, permanent subtitle burning, extraction, removal and stream listing. MKV workflows preserve existing subtitle tracks and attachments as described in the script. For non-UTF-8 subtitle files, the script also supports the `SUB_CHARSET` environment setting.

### Repair & Sync

```bash
vc --diagnose movie.mkv
vc --repair movie.mkv
vc --quickfix movie.mp4
vc --sync-shift -250 movie.mp4
vc --repair-lab movie.mp4
```

The repair tools inspect issues such as timestamps, variable frame rate, audio/video offsets and playback compatibility. Results are checked by the tool; keep an independent copy of important source videos.

### Logo and watermark tools

```bash
vc --delogo movie.mp4
vc --logo-detect movie.mp4
vc --delogo --logo-mode moving clip.mp4
```

Detection and removal quality depends on the footage. Complex backgrounds and large overlays may not be reconstructed perfectly.

In 3.8.2+, detection also checks logos that appear in the first frame, then checks detected outlines through logo-free stretches and rechecks fixed logos that moved away from their first-frame position.

### Frames, GIF, audio and thumbnails

The tools menu includes frame extraction, GIF creation, audio extraction and thumbnail/contact-sheet creation. Frame extraction supports a selected time range and image formats documented by the script.

### Speed Lab & Auto-Tune

```bash
vc --tune movie.mp4
vc --race movie.mp4
vc --race-cores movie.mp4
vc --stamina movie.mp4
vc --race-all movie.mp4
vc --cpu
```

These tools benchmark the current device. Results vary with the phone, thermal state, FFmpeg build and source video.

### `.w6w` encrypted vault

```bash
vc --w6w pack trip.w6w movie.mp4 movie.srt cover.jpg notes.txt
vc --w6w pack trip.w6w --password --comment "Trip backup" movie.mp4
vc --w6w info trip.w6w
vc --w6w verify trip.w6w
vc --w6w extract trip.w6w -o restored
vc --w6w convert trip.w6w --to mp4 -o converted
vc --w6w play trip.w6w
vc --w6w key show
vc --w6w key export
vc --w6w key import <hex-key>
```

The vault can package and manage supported media and document files. New vault files use integrity checks and 16-byte-salt PBKDF2-HMAC-SHA256 password encryption when password mode is used; existing older vault files remain readable.

Version 3.8.1 hardened vault metadata handling and added safe validation of manifest fields and subtitle language tags. Back up your device key securely if you use device-key mode; losing the key can make vault contents unrecoverable.

## 🩺 Diagnostics and self-test

```bash
vc --doctor
vc --setup
vc --selftest
vc --selftest full
vc --selftest ai
vc --version
vc -h
```

`vc --doctor` reports available tools and features. Optional encoders and filters depend on the FFmpeg build installed on the device.

`vc --selftest ai` builds the AI engine and tests the lite, standard and art models. In 3.8.3+, all self-test subprocesses run in isolated process groups, so timeouts stop child FFmpeg processes instead of leaving them running.

## 📚 Documentation

- [Full version history](CHANGELOG.md)
- [Source script](vc.sh)
- [Installer](install.sh)
- [Report a bug or request a feature](https://github.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux/issues)

## ⚠️ Notes

- VidCompress is designed primarily for Termux on Android.
- Some features require optional packages or FFmpeg filters/codecs.
- Processing speed, output size and quality depend on the device and source video.
- Always keep backups of important media before editing or deleting originals.
- Use only media you have the right to process.

## 🤝 Contributing

Issues and pull requests are welcome. Before submitting changes, validate shell syntax and run the project's self-tests where possible:

```bash
bash -n vc.sh
vc --selftest full
```

## 👤 Credits

Created by **W6W**.

---

<a name="persian"></a>

<div dir="rtl">

# 🎬 ویدکامپرس (VidCompress)

**مجموعه ابزار حرفه‌ای ویدیو برای گوشی و Termux با موتور FFmpeg**

فشرده‌سازی، تعمیر، مدیریت زیرنویس، تثبیت تصویر، استخراج فریم و ابزارهای کاربردی ویدیویی؛ همه در یک اسکریپت Bash.

![Version](https://img.shields.io/badge/version-3.9.2-blue)

## ✨ قابلیت‌ها

- 📉 فشرده‌سازی هوشمند با پریست‌های H.264، H.265، AV1 و VP9، تعیین کیفیت یا حجم هدف و پردازش دسته‌ای.
- 🛠️ مرکز تعمیر و همگام‌سازی صدا و تصویر برای بهبود سازگاری با تلویزیون و پخش‌کننده‌ها.
- 💬 استودیوی زیرنویس برای چسباندن نرم‌افزاری، حک دائمی، استخراج، حذف و بررسی ترک‌ها؛ همراه با پشتیبانی از بسیاری از زیرنویس‌های فارسی Windows-1256 و UTF-16.
- 🧼 شناسایی و حذف لوگو و واترمارک ثابت یا متحرک.
- ✨ بهبود تصویر و ویدیو با آنالیز خودکار، فیلترهای کلاسیک و مدل‌های اختیاری AI مبتنی بر ncnn.
- 🤖 ارتقای هوشمند Real-ESRGAN با مدل‌های lite، standard و art روی CPU گوشی.
- 🎯 **Frame Stabilizer در نسخه 3.6.0:** شناسایی و دنبال‌کردن قاب چهارضلعی مانند نمایشگر، صفحه گوشی یا کاغذ و سپس برش، قفل، جداسازی یا تثبیت آن.
- 🎞️ استخراج فریم، ساخت GIF، استخراج صدا و ساخت تصویر بندانگشتی.
- ⚡ آزمایشگاه سرعت و Auto-Tune برای سنجش عملکرد دستگاه.
- 🔐 گاوصندوق رمزگذاری‌شده `.w6w` برای نگهداری فایل‌های رسانه‌ای و متنی با اعتبارسنجی و بررسی یکپارچگی.
- 🧪 تست خودکار کامل، سریع و AI برای بررسی عملکرد ابزارها.
- 📱 رابط گروه‌بندی‌شده و دوستدار گوشی با مرکز هوش مصنوعی، مرورگر ویدیوها و نمایش متحرک پیشرفت عملیات.
- 🧾 مرکز گزارش برای جمع‌آوری اطلاعات عیب‌یابی، کپی یا ذخیره گزارش، اشتراک‌گذاری گزارش‌ها و مرور هشدارها و خطاها.

## 📦 نصب در Termux

```bash
curl -fsSL https://raw.githubusercontent.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux/main/install.sh | bash
```

پس از نصب:

```bash
vc --setup
vc --doctor
vc --selftest
vc
```

### نصب دستی

```bash
pkg update && pkg upgrade -y
pkg install -y git ffmpeg
termux-setup-storage

git clone https://github.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux.git
cd V.C.-a-video-compresser-for-termux

bash vc.sh --install
vc --setup
vc --selftest
```

## 🎯 تثبیت قاب (Frame Stabilizer) — نسخه 3.6.0

این قابلیت می‌تواند قاب چهارضلعی یک نمایشگر، گوشی، برگه کاغذ یا تصویر را در ویدیو شناسایی و گوشه‌های آن را دنبال کند.

| حالت | عملکرد |
|---|---|
| `crop` | برش محتوای قاب، اصلاح پرسپکتیو و ثابت نگه‌داشتن تصویر |
| `lock` | ثابت نگه‌داشتن قاب در یک موقعیت و حرکت صحنه اطراف |
| `isolate` | نگه‌داشتن محتوای قاب و سیاه یا شفاف‌کردن فضای بیرونی |
| `inplace` | تثبیت قاب در مسیر حرکتی خودش با حفظ بخش عمده تصویر اطراف |
| `global` | تثبیت کل تصویر بدون شناسایی قاب |

### نمونه دستورها

```bash
vc --frame-stab crop tv_clip.mp4
vc --frame-stab lock phone.mp4
vc --frame-stab isolate phone.mp4
vc --frame-stab global shaky_clip.mp4
vc --frame-detect clip.mp4
```

تعیین دستی گوشه‌ها:

```bash
vc --frame-stab crop \
  --frame-corners "20%,15% 80%,15% 80%,85% 20%,85%" \
  clip.mp4
```

گزینه‌های مهم شامل `--frame-bg`، `--frame-corners`، `--frame-pick`، `--frame-detect`، `--frame-smooth`، `--frame-inset`، `--frame-aspect`، `--frame-detail` و `--frame-preview` هستند.

خروجی شفاف در حالت‌های `lock` و `isolate` پشتیبانی می‌شود. طبق توضیحات اسکریپت، این قابلیت برای ردیابی به GPU یا Python نیاز ندارد.

## 🧰 ابزارهای اصلی

### بهبود و افزایش کیفیت

```bash
vc --enhance old_clip.mp4
vc --enhance --enhance-preset restore --enhance-scale 2x photo.jpg
vc --enhance --enhance-scale 1080p --enhance-level 2 picture.jpg
vc --enhance-analyze movie.mp4
vc --ai-status
vc --ai-install
vc --enhance --enhance-preset ai photo.jpg
vc --enhance --enhance-preset ai --ai-model standard video.mp4
vc --selftest ai
```

ابزار بهبود ابتدا نویز، بلاک‌های فشرده‌سازی، تاری، روشنایی، کنتراست و رنگ را تحلیل می‌کند و فقط مراحل لازم را اجرا می‌کند. خروجی ویدیو با کیفیت بالا ساخته می‌شود و صدای اصلی در صورت امکان نگه‌داری می‌شود.

مدل‌های AI داخلی عبارت‌اند از `lite` برای سرعت، `standard` برای بالاترین کیفیت و `art` برای نقاشی و انیمه. حجم تقریبی آن‌ها بهترتیب 2.4، 33 و 9 مگابایت است. موتور Real-ESRGAN روی CPU دانلود و ساخته می‌شود و به GPU نیاز ندارد.

گزینه‌های مهم بهبود عبارت‌اند از `--enhance-preset`، `--enhance-level`، `--enhance-scale`، `--enhance-denoise`، `--enhance-deblock`، `--enhance-sharpen`، `--enhance-color`، `--enhance-grain`، `--enhance-fps`، `--enhance-format` و `--enhance-engine`.

### فشرده‌سازی

پریست‌هایی مانند `balanced`، `quality`، `small`، `tiny`، `social`، `compat`، `fast`، `turbo`، `target`، `hardware`، `av1` و `web` در پروژه معرفی شده‌اند.

### تعمیر و همگام‌سازی

```bash
vc --diagnose movie.mkv
vc --repair movie.mkv
vc --quickfix movie.mp4
vc --sync-shift -250 movie.mp4
vc --repair-lab movie.mp4
```

### زیرنویس

```bash
vc --sub
vc -y --srt auto movie.mp4
vc -y --srt-burn auto movie.mp4
```

### حذف لوگو

```bash
vc --delogo movie.mp4
vc --logo-detect movie.mp4
vc --delogo --logo-mode moving clip.mp4
vc --delogo --logo-box 1500:40:360:120 -y clip.mp4
```

از نسخه 3.8.2 به بعد، لوگوهای ظاهرشده در اولین فریم، لوگوهای جابه‌جا‌شده از موقعیت اولیه و لوگوهای متحرک دقیق‌تر تشخیص داده می‌شوند.

### گاوصندوق `.w6w`

```bash
vc --w6w pack trip.w6w movie.mp4 movie.srt cover.jpg notes.txt
vc --w6w pack trip.w6w --password --comment "Trip backup" movie.mp4
vc --w6w info trip.w6w
vc --w6w verify trip.w6w
vc --w6w extract trip.w6w -o restored
vc --w6w convert trip.w6w --to mp4 -o converted
vc --w6w play trip.w6w
vc --w6w key show
```

فایل‌های جدید در حالت رمز عبور از 16 بایت salt و PBKDF2-HMAC-SHA256 استفاده می‌کنند و فایل‌های قدیمی هنوز قابل باز شدن هستند. نسخه 3.8.1 اعتبارسنجی فیلدهای manifest و برچسب زبان زیرنویس را تقویت کرده است.

### آزمایش عملکرد گوشی

```bash
vc --tune movie.mp4
vc --race movie.mp4
vc --race-cores movie.mp4
vc --stamina movie.mp4
vc --race-all movie.mp4
vc --cpu
```

### بررسی سلامت

```bash
vc --doctor
vc --setup
vc --selftest ai
vc --selftest full
vc --version
vc -h
```

## ⚠️ نکات مهم

- پروژه در درجه اول برای Termux در اندروید طراحی شده است.
- بعضی قابلیت‌ها به ابزارها، کدک‌ها و فیلترهای اختیاری FFmpeg نیاز دارند.
- سرعت و کیفیت خروجی به گوشی، فایل ورودی و نسخه FFmpeg بستگی دارد.
- پیش از ویرایش یا حذف فایل‌های مهم، نسخه پشتیبان داشته باشید.
- در صورت استفاده از گاوصندوق، کلید دستگاه را در مکانی امن پشتیبان‌گیری کنید.

## 📚 مستندات و مشارکت

- [تاریخچه کامل تغییرات](CHANGELOG.md)
- [کد اصلی](vc.sh)
- [نصب‌کننده](install.sh)
- [گزارش مشکل و پیشنهاد قابلیت](https://github.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux/issues)

**سازنده: W6W**

</div>
