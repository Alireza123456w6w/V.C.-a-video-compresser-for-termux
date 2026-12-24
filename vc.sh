#!/usr/bin/env bash
# =============================================================================
#  VidCompress (vc) v3.9.2 - ffmpeg video compression toolkit for Termux
#  Creator : W6W
#  Website : offers-pishnahadat.vercel.app
#
#  Quick start (in Termux):
#     bash vc.sh --setup      # install ffmpeg + storage access
#     bash vc.sh --install    # install the "vc" command
#     vc                      # interactive menu
#     vc --sub                # subtitle studio (SRT add/extract/remove)
#     vc --repair movie.mp4   # fix A/V sync drift (TV & USB player ready)
#     vc --frames movie.mp4 -S 1:30 -E 1:40   # EVERY frame 1:30 -> 1:40 into a new folder
#     vc --race movie.mp4     # which preset is fastest / smallest / best quality on THIS phone?
#     vc --race-all movie.mp4 # + CPU-core test + heat test (does speed drop while it runs?)
#     vc --cpu                # CPU layout (big/little cores), pinning, sensors
#     vc --tune               # AUTO-TUNE: test this phone, pick + save the fastest settings
#     vc --delogo video.mp4   # find the logo / watermark by itself and paint it out (NEW)
#     vc -y -p target -t 95 video.mp4     # CLI: compress to ~95 MB
#     vc -h                   # all options
#
#  What's new in 3.9.2:
#   + New progress display everywhere: animated, with a bar, percent, stage, elapsed and remaining time.
#   + LOG CENTER (menu g, vc --logs, vc --report): one report with everything, copied to the clipboard,
#     saved to Download or shared. Warnings and errors are kept in a journal.
#   + Prerequisites: only what is missing is installed (new group: vc --setup ai); libomp is no longer asked for.
#
#  What's new in 3.9.1:
#   + FIXED (AI install on Termux): the small AI tool was linked with ncnn only; ncnn on Android also needs liblog / libandroid.
#   + A ncnn build from an earlier, unfinished install is used again (no second long build); link errors are shown on screen.
#   + Build tools are installed one by one; the previous install log is kept; shorter AI status in the AI center.
#
#  What's new in 3.9.0:
#   + New menu design (grouped, two columns, adapts to the screen width; NO_COLOR respected) and an AI center (menu a).
#   + FIXED: parallel jobs with the same file name overwrote each other (MP4: one result silently lost; MKV / WebM: one failed).
#   + FIXED: a relative -o folder failed for MKV / WebM (and two-pass) outputs.
#   + FIXED: the frame finder / AI frame export still wrote repeated time stamps (ffmpeg warnings on every run).
#   + FIXED: Ctrl+C left the temporary folders of the AI / logo / stabilizer routes behind.
#   + AI: the build uses as many jobs as the free RAM allows (with a one-job retry), a stalled download stops,
#     the chosen model is remembered.
#
#  What's new in 3.8.3:
#   + FIXED: when a self-test ran out of time, only the test itself was stopped - ffmpeg and anything it started kept running (CPU,
#     battery). Every test now runs as its own process group and the WHOLE group is stopped (checked with nested sleep / ffmpeg).
#   + New test: the logo that is not at its place in the first picture, in FIXED mode too (full self-test).
#   + The AI build prints the full 40-character ncnn commit it checked.
#
#  What's new in 3.8.2:
#   + FIXED (logo remover): a logo on screen from the very first frame could be left there for the first seconds (busy or bright
#     background: the window scan did not see it). vc now looks for the found logo's OUTLINE in every stretch without a logo
#     (moving mode) and, in fixed mode, when the logo is not at its place in the first picture.
#   + A duplicated helper (free_bytes) removed.
#
#  What's new in 3.8.1:
#   + SECURITY: a hostile .w6w (shared with its password) could RUN COMMANDS on the phone just by being looked at (--w6w info).
#     Every manifest field is now checked before it is used, and "info" verifies the file's integrity code like the other commands.
#     Also: a subtitle language tag can no longer write outside the folder; odd file names are ignored by the finders.
#   + .w6w: 16-byte salt for new files (PBKDF2-HMAC-SHA256). Old files still open. Files made now need vc 3.8.1+.
#   + FIXED: the FRAME STABILIZER could not follow any frame (an awk name clash). All modes work now.
#   + AI mode: the ncnn source is checked against the release commit; model files are remembered by SHA-256 and checked on every use.
#     AI video: phone videos with a variable frame rate keep their length; free space is checked first; any audio codec works.
#   + vc --selftest ai : builds the AI engine and really runs all three models. New tests in quick / full.
#
#  What's new in 3.8.0:
#   + AI MODE: vc --enhance --enhance-preset ai FILE (menu 15 -> 6). Real-ESRGAN (open source) on the phone's CPU through ncnn. vc DOWNLOADS everything
#     itself the first time: the ncnn source, the model files (lite 2.4 MB / standard 33 MB / art 9 MB) and builds ncnn (only the 19 layers needed:
#     a few minutes, once) plus a small tool (embedded in this file). --ai-install / --ai-status / --ai-model / --ai-tile / --ai-threads.
#     Pictures (up to ~2.5 MP) and videos (picture by picture; vc measures one picture first and tells how long it will take).
#   + fix: the frame finder no longer stops on phone videos with a variable frame rate ("non monotonically increasing dts").
#
#  What's new in 3.7.0:
#   + ENHANCER (menu 15 / e, vc --enhance FILE ...) for pictures AND videos. It first LOOKS at the material (noise, block artefacts,
#     softness, brightness, colour - measured on crops at full resolution) and builds only the chain it needs:
#     deblock -> denoise -> deband -> enlarge (lanczos) -> detail (CAS + clarity) -> tone / colour -> grain.
#     Clean material is left alone. Presets: auto, restore, upscale, crisp, clean; --enhance-level 1-3; every stage can be forced or turned off.
#     An AI upscaler (realesrgan / realsr / waifu2x ncnn, or --enhance-ai-cmd) is used when it is installed; otherwise the classic engine.
#     --enhance-analyze shows what was measured and what would be done, without writing anything.
#
#  What's new in 3.6.0:
#   + FRAME STABILIZER (menu 14 / vc --frame-stab MODE FILE): finds a frame, screen, phone or sheet of paper (any four-sided object)
#     by itself - like the logo finder, with a numbered preview picture to pick from - and follows it in EVERY picture with
#     sub-pixel edge tracking (about 0.5 px accurate; no GPU, no python, only ffmpeg + awk). Modes:
#       lock     the frame stays in ONE place, the scene moves around it
#       isolate  like lock, but only the frame's content stays (the rest black, or transparent = WebM with alpha)
#       crop     a new picture that is only the frame's content: perspective removed, perfectly still
#       inplace  the frame is steadied (follows only its own slow path), the rest of the picture is left as it is
#       global   no frame: steady the whole picture (vidstab, or deshake)
#     options: --frame-bg black|alpha, --frame-corners "x,y x,y x,y x,y" (give the frame yourself), --frame-pick N,
#              --frame-detect (look only), --frame-smooth S, --frame-inset P, --frame-aspect W:H, --frame-detail low|normal|high
#
#  What's new in 3.5.3 (logo remover, both kinds):
#   + MOVING LOGOS - the first frame is checked, and the scan is much tighter:
#     - the first scanning window starts exactly AT the first frame, a short extra window watches the first and one the last
#       seconds, and then the very first / last frame is asked directly: if the logo is on there, its span is stretched to reach it
#     - the windows overlap (50 %, --logo-overlap) and are shorter (3 s instead of 5 s), up to 90 of them instead of 36:
#       a place where the logo stays only 3 s is now found (before: it needed about 7 s)
#     - every switch time is found with ONE presence scan at 12 frames per second (about 0.08 s accurate, was ~0.35 s with
#       several single-frame questions); a span no longer starts at 0 just because it was seen in the first window
#     - a place seen only once (the logo's first seconds before it hops away) is accepted when it has the size and the
#       outline of a place that is already accepted
#   + FIXED LOGOS - sampling begins at the first frame and ends at the last (before: 3 % to 97 %), 25 frames instead of 21,
#     frames are taken at their exact time (accurate seek; --logo-fast-seek brings the old keyframe seek back)
#   + BOTH: every logo found is re-checked at (nearly) full resolution by itself - a tighter box and a sharper outline, so less
#     of the picture is repainted (what "r" in the editor did before; --logo-no-refine turns it off)
#   + New options: --logo-overlap, --logo-no-refine, --logo-fast-seek. Defaults changed: --logo-window 3, --logo-windows 90.
#
#  What's new in 3.5.2:
#   + FIXED (found by the self-test on a real phone): converting a Windows-1256 / UTF-16 / legacy subtitle needed `iconv`, which
#     Termux may not have - the embed then failed. UTF-8 detection and the conversion of the single-byte code pages
#     (Windows-1250..1258, 874: Persian, Arabic, Russian, Turkish, Greek, Hebrew, Baltic, Central European, Thai, Vietnamese)
#     are now built in (pure awk). iconv is only needed for Chinese / Japanese / Korean files.
#   + The self-test got a second subtitle test (encodings without iconv) and shows the ffmpeg error when the MKV test fails.
#
#  What's new in 3.5.1:
#   + SUBTITLES INTO MKV, rebuilt (Subtitle Studio "Embed" and the --srt / --mkv compress path). Fixed:
#     - existing PGS / VobSub (Blu-ray) subtitle tracks were thrown away; every existing track is now copied as it is
#     - existing ASS / SSA tracks were converted to plain SRT (style and positions lost); they are now copied untouched
#     - fonts attached to the MKV were dropped (ASS lost its look); attachments are kept
#     - FLAC / DTS / TrueHD / Opus audio was re-encoded to AAC 128k - for ALL tracks, judged by the first one only;
#       in an MKV the audio is now always copied (MP4: each track is judged on its own, 5.1 gets a fitting bitrate)
#     - a Persian / Arabic .srt saved as Windows-1256 (or UTF-16, any non-UTF-8 text) made ffmpeg fail or store garbage:
#       the encoding is detected and converted to UTF-8 (Persian: Arabic yeh / kaf -> ی / ک). SUB_CHARSET=CP1256 forces one.
#       The same conversion now also runs before burning and in the compress path
#     - .srt names containing [brackets] * ? were never found next to the video (find read them as wildcards)
#     - MKV language tag is the 3-letter code; "Mkv" file extension; "persian" / "fa-IR" typed as the language work
#     - a container without a duration no longer blocks embedding; free space is checked first; an empty or
#       non-subtitle file gives a clear message; the result (track count, length) is checked before it replaces anything
#   + NEW: the new track can be made the default one (other tracks lose the default flag); a summary says what was kept.
#
#  What's new in 3.5:
#   + SUBTITLE FINDER: attaching an .srt no longer means typing a path. Subtitle Studio (embed / burn) and
#     Settings 17 now open a finder like the video finder: the newest .srt files of the whole phone, the ones
#     named like the video first (marked *), type a word to search, a number to pick, p to type a path.
#   + FIXED: when several .srt files sat next to a video, the list was captured instead of shown (the choice
#     could not work) and a compress run could wait unseen for an answer. Without a screen the exact-name
#     file now wins; with a screen you get a numbered list.
#
#  What's new in 3.4:
#   + MOVING LOGOS (--logo-mode moving, menu l asks: fixed or moving): hopping / coming-and-going
#     watermarks are found window by window, grouped by place, each with its own time spans
#     (jump times refined by a presence test, about 0.2 s accurate in the test).
#   + NUMBERED PREVIEW + EDITOR: every logo gets a red box and a number on the preview picture. Type the
#     number to grow / shrink / move the box (or one edge), set its time span, delete it, add a box, or let
#     vc look again, finer, around it. The preview is redrawn and opened after every change.
#   + FIXED: "This ffmpeg build lacks the filter(s) ..." on ffmpeg 8.x - the filter check parsed the
#     layout of `ffmpeg -filters`, which differs between versions; it now asks ffmpeg directly.
#   + New options: --logo-mode, --logo-window, --logo-windows, --logo-no-open; --logo-box accepts @a-b time spans;
#     LOGO_DEBUG=1 prints what every scanning window found.
#
#  What's new in 3.3:
#   + LOGO REMOVER (vc --delogo FILE, Tools 13, menu l): finds fixed logos / watermarks / TV bugs
#     BY ITSELF (median of 21 frames -> edges of brightness + colour -> compact clusters), builds a
#     mask that follows the logo's outline and paints it out: shape-following fill, light blur, then
#     grain / texture copied from the same frame next to the logo, feathered in. Shows the places it
#     found, saves a before/after preview, asks before it starts. Manual boxes: --logo-box X:Y:W:H.
#     Honest limit: smooth / blurry / grainy backgrounds are near perfect; a big logo over sharp,
#     detailed content cannot be rebuilt exactly (only AI inpainting does that).
#   + FIXED: `vc --selftest full` stopped at "diagnose" and at "repair lab" until Enter was
#     pressed: the tests inherited the terminal as their input, so a hidden question (output was
#     captured) waited for a key. Tests now run with no input and a time limit, vc never waits for
#     a key when its output is not a screen, and a question with no input takes its default.
#   + Cleaned up: three leftover duplicate copies of five .w6w helper functions and five unused
#     functions were removed; the encoder list is read once instead of at every check.
#
#  What's new in 3.2:
#   + FIXED (serious, since 3.1): eight .w6w helper functions had been lost by a faulty edit,
#     so packing printed "Created" but produced an unusable file. Restored. 3.0 / 3.0.1 were
#     fine; files made with 3.1 / 3.1.1 must be created again. vc now checks at start of
#     every vault command that all its functions exist and says so if the file is incomplete.
#   + .w6w is verified when it is made: every pack re-opens its own result (MAC, manifest,
#     whole archive) and deletes it with an error instead of reporting a false success;
#     tar/openssl failures are no longer hidden.
#   + Extraction only takes the named items, refuses links/odd entries and sanitises names.
#   + Password-mode files now use PBKDF2 with 600000 rounds (flag in the header; older
#     200000-round files still open).
#   + "Delete original" now decodes the WHOLE output first and keeps the original if there is
#     any error.
#   + vc --selftest [full]: built-in automatic test of vc on YOUR phone (compress, containers,
#     frames, repair, parallel + screen rotation, installer, the whole .w6w vault).
#
#  What's new in 3.1.1:
#   + FIXED: rotating the phone (or resizing Termux) while a parallel batch ran made vc
#     stop waiting for the jobs: results were lost and "stats/results: No such file"
#     errors appeared. Every wait now survives window-size signals.
#   + FIXED: the percentage line vanished in parallel mode. A single file is now always
#     processed one at a time WITH the bar, and with several files in parallel vc shows
#     one live line: [1/3] 42% 1.3x  [2/3] 17% ...  Job messages appear when each job ends.
#
#  What's new in 3.1:
#   + REPAIR LAB (Repair menu 7, or vc --repair-lab FILE): runs every repair method on
#     your video (quick remux, smart Auto-Repair, full rebuild, rescue, MP4Box and
#     untrunc when installed), measures time + size, re-checks each result (does it
#     play to the end, are problems left?) and keeps the fastest result that is
#     completely fixed. Unreadable MP4s also get MP4Box / untrunc automatically.
#   + AUTO-INSTALLER (vc --setup, Tools 8): installs ffmpeg and every helper the
#     features need (openssl, xz, tar, gpac/MP4Box, util-linux, less, termux-api ...)
#     one by one, with retries and a clear table of what worked. vc --doctor shows
#     the status. Missing helpers are also offered on the spot when a feature needs one.
#   + Fixed: -k vp9 was rejected on the command line.
#
#  What's new in 3.0:
#   + FORMATS: reads far more video formats (MPEG/VOB/TS/M2TS, WMV/ASF, FLV, RM/RMVB,
#     OGV, MXF, DV, 3GP, raw H.264/H.265 and more - anything ffmpeg can decode works,
#     also files with unusual extensions when you type the path). Output containers:
#     MP4, MKV, WebM, MOV, AVI, TS (vc picks matching codecs: WebM = VP9/AV1 + Opus,
#     AVI = H.264 + MP3, subtitles only where the container can hold them).
#   + NEW CODEC: VP9 (+ preset "web" -> WebM) next to x265, x264, AV1, hardware.
#   + Interlaced sources (DVD, TV recordings) are deinterlaced automatically (also in
#     Repair); optional AUTO-CROP removes black bars (smaller files).
#   + .w6w VAULT: a new container that holds videos, pictures, audio, text, scripts,
#     subtitles... encrypted. vc detects what each item is, and can list, play,
#     extract and convert them. See menu w or: vc --w6w
#
#  What's new in 2.8:
#   + PICK FROM THE QUEUE: in Repair & Sync and in the Tools (GIF / audio / thumbnails /
#     info) you now choose WHICH of the videos you queued earlier to work on: one
#     (type its number), several (1 3 5-7) or all (a / Enter). The rest of the queue
#     stays untouched for later.
#
#  What's new in 2.7:
#   + "a" = ADD ALL: in the video finder, a adds EVERY video that is found (or every
#     search result), not just one page. Tools (GIF / audio / thumbnails) and
#     Repair open the same finder when the queue is empty, so a works everywhere.
#   + FOLDER BROWSER FIXED: on phones where ~/storage/shared is a link, it showed only
#     "/sdcard" with no folders and no videos. Now it lists folders (with how many
#     videos each holds, newest first), x shows empty folders too, aa adds everything
#     inside a folder including sub-folders, u goes up. Folders typed as /sdcard or
#     ~/storage/shared also work on the command line now.
#   + Queued videos are now ticked correctly in the finder list on every phone.
#
#  What's new in 2.6:
#   + QUEUE FOR EVERYTHING: pick many videos once (menu 1), then Repair & Sync
#     (diagnose / auto-repair / quick fix / audio shift) and the Tools (GIF,
#     audio, thumbnails) run over the whole queue ONE AFTER ANOTHER on their own.
#     Questions are asked once and reused; failures never stop the queue; a
#     summary lists every file. Diagnose-all offers to repair only the broken ones.
#   + REPAIR IS MORE RELIABLE: RESCUE MODE (if the first attempt fails, vc retries
#     by re-encoding and skipping damaged data), a VERIFY step on every output
#     (length, audio/video length, the end of the file really decodes), disk-space
#     check BEFORE a long job, original date kept (file time + creation_time, so the
#     gallery keeps its place), damaged headers read with a bigger probe, HDR warning.
#
#  What's new in 2.5:
#   + EASY VIDEO FINDER: menu 1 now shows your NEWEST videos from the whole phone
#     (Camera, Download, Telegram, WhatsApp...) as a short list. Pick by number,
#     or just TYPE PART OF A NAME to search. Nothing to browse, nothing to paste.
#   + AUTO-TUNE (menu t, first launch, or vc --tune): you say what matters
#     (speed / balanced / small / quality); vc races every preset on one of your
#     videos, scores the quality (SSIM), tests the CPU setup, then picks and SAVES
#     the best preset and CPU settings for this phone. Offered once at first start.
#   + Speed lab is now on the main menu (t).
#
#  What's new in 2.4:
#   + BIG-CORE PINNING: on phones with big + little cores (e.g. 4 fast + 4 slow)
#     vc finds the fast cores and runs ffmpeg only on them, with the encoder
#     thread count matched to those cores, so slow cores no longer hold the
#     encode back. OFF by default (all cores) because it only helps on some phones:
#     test it with vc --race-cores, then enable with --cores auto or Settings 24.
#   + SPEED LAB (vc --race-all, Tools 12): preset race now also scores quality
#     (SSIM); a CPU test compares all cores / fewer threads / big cores only;
#     a HEAT TEST repeats the same encode and shows speed, temperature and CPU
#     clock per round so you can SEE thermal throttling. It can save the best
#     CPU setup as your default.
#   + --threads N / Settings 25: fixed encoder thread budget.
#
#  What's new in 2.3:
#   + FRAME EXTRACTOR: choose a start and an end time, vc creates a new folder
#     and writes EVERY frame between the two points as images (JPG / PNG / BMP /
#     WebP). Frame-exact (never duplicates or drops frames, even on variable
#     frame rate videos), checks free space first, builds on fast local storage
#     and moves the finished folder in one pass. Menu: f   CLI: --frames
#   + PRESET RACE: encodes a short sample with every preset and shows the real
#     speed, estimated size and estimated time on YOUR device (vc --race).
#   + Much less overhead: one ffprobe call instead of 3-5 per file, repair
#     diagnosis scans its 3 sections in parallel, progress bar and menus no
#     longer fork helper processes, file sizes are cached.
#   + Parallel batches share the CPU properly (threads are split between jobs
#     instead of every job fighting for all cores).
#   + Audio that is already AAC at or below the target bitrate is copied
#     instead of re-encoded: faster AND no generation loss.
#   + The frame-rate filter now runs BEFORE scaling/denoise, so dropped frames
#     are never processed. New option: sharper Lanczos downscaling (Settings 23
#     or --lanczos; a bit bigger files, off by default).
#   + --resume skips files whose finished output already exists; directories
#     passed on the command line no longer re-compress earlier outputs.
#   + Options may now come before or after the files (vc movie.mp4 -p turbo -y).
#   + Fixed: with --nosubs (or bitmap subtitles) plus --srt, old subtitle tracks
#     were still mapped; HDR sources now get a clear warning.
#
#  What's new in 2.2:
#   + FIXED the Android error "Unable to re-open ... output file for
#     shifting data / Error writing trailer": every MP4 is now BUILT on fast
#     local storage (Termux-private) and moved to the destination in one
#     pass. Also faster, atomic, and no .part files left in your folders.
#   + Repair speed overhaul - speed first, quality never below before:
#     - Turbo re-encode by default: CRF 16 @ veryfast = the quality of
#       CRF 18 @ medium, roughly 2x faster
#     - Smart tiers: remux-only / audio-only rebuild (minutes!) / full
#       rebuild - re-encodes ONLY what is actually broken
#     - Parallel repair:  vc --repair a.mp4 b.mp4 -j 4
#   + Drift-proof timestamps: detects & rebuilds millisecond-rounded frame
#     timestamps (the No.1 cause of GRADUAL drift on TVs) and drops the old
#     forced 90000 timescale that itself planted rounding on 23.976 fps films
#   + Deeper diagnosis: samples 3 sections of the file (start/middle/end),
#     stricter audio checks (mp3 & 44.1 kHz now flagged for TV safety)
#
#  What's new in 2.1:
#   + Repair & Sync Center: fixes videos that play fine in VLC but drift
#     out of sync (or refuse to play) on TVs / USB players:
#       - Diagnose    : finds variable frame rate, bad audio rates,
#                       A/V start offsets, missing faststart, TV-unsafe codecs
#       - Auto-Repair : VFR -> CFR, 48 kHz AAC, H.264, clean timestamps,
#                       faststart MP4 - re-encodes ONLY what is broken
#       - Quick fix   : seconds-fast remux (faststart + clean timestamps)
#       - Shift audio : move the soundtrack by +/- milliseconds
#   + CLI: --repair, --diagnose, --quickfix, --sync-shift, --oldtv, --stereo
#
#  What's new in 2.0:
#   + Subtitle Studio: embed (soft) / burn (hard) / extract / remove SRT
#   + Results menu: open output in player, compare table, side-by-side
#     comparison video (ORIGINAL vs COMPRESSED)
#   + Parallel batch compression (multiple files at once)
#   + AV1 (SVT-AV1) next-gen codec support
#   + Faster tuned presets (balanced now uses encoder speed "fast")
#   + Real folder browser for picking videos
#   + Tools: GIF maker, audio extraction, thumbnails / contact sheet
#   + MP4 / MKV output, keep-subtitle-tracks option, configurable
#     "after finishing" action
# =============================================================================

VERSION="3.9.2"
CREATOR="W6W"
WEBSITE="offers-pishnahadat.vercel.app"
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/vidcompress"
CONF="$CONF_DIR/settings.conf"
PROF_DIR="$CONF_DIR/profiles"
LOG="$CONF_DIR/last_run.log"
JOURNAL="$CONF_DIR/logs/journal.log"
VIDEO_EXT='mp4|m4v|mov|qt|mkv|mk3d|webm|avi|divx|xvid|wmv|asf|wm|flv|f4v|3gp|3g2|3gpp|mpg|mpeg|mpe|m1v|m2v|mpv|ts|m2ts|mts|m2t|tp|trp|vob|ogv|ogm|rm|rmvb|mxf|dv|dif|mj2|y4m|ivf|nut|gxf|amv|bik|smk|vro|evo|wtv|dvr-ms|mjpeg|mjpg|h264|264|h265|265|hevc|avc|vc1|lrv|insv|mp4v'
SETTING_VARS="CODEC CRF VBR SPEED HEIGHT FPS ABR AUDIO TARGET_MB DENOISE STRIP_META OUTDIR SUFFIX PRESET_NAME PARALLEL_JOBS KEEP_SUBS SUB_MODE SUB_FILE SUB_LANG SUB_SIZE SUB_COLOR OUT_EXT FINISH_ACTION SKIP_DONE FRAME_FMT FRAME_Q FRAME_STEP FRAME_H SCALER CORES THREADS DEINT AUTOCROP AI_MODEL"
PRESET_LIST="balanced quality small tiny social compat fast turbo target hardware av1 web"

# ------------------------------------------------------------------ colors ---
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  C_B=$'\e[1m'; C_D=$'\e[2m'; C_R=$'\e[31m'; C_G=$'\e[32m'
  C_Y=$'\e[33m'; C_C=$'\e[36m'; C_0=$'\e[0m'
else
  C_B=; C_D=; C_R=; C_G=; C_Y=; C_C=; C_0=
fi
ui_clear() { (( ${SPIN_DEPTH:-0} > 0 )) && [[ -t 2 ]] && printf '\r\033[K' >&2; return 0; }
journal()  {   # $1 kind $2 text : the history of warnings and errors (used by the log center)
  [[ -n ${JOURNAL:-} ]] || return 0
  [[ -d ${JOURNAL%/*} ]] || mkdir -p "${JOURNAL%/*}" 2>/dev/null || return 0
  local t='~'
  printf '%(%F %T)T %-4s %s\n' -1 "$1" "${2//"$HOME"/$t}" >> "$JOURNAL" 2>/dev/null; return 0
}
ok()   { ui_clear; printf '%s\n' "${C_G}✔ $*${C_0}"; }
warn() { ui_clear; journal WARN "$*"; printf '%s\n' "${C_Y}! $*${C_0}" >&2; }
err()  { ui_clear; journal ERR "$*"; printf '%s\n' "${C_R}✘ $*${C_0}" >&2; }
info() { ui_clear; printf '%s\n' "${C_C}$*${C_0}"; }

# ========================================================== PROGRESS DISPLAY (v3.9.2)
SPIN_PID=""; SPIN_DEPTH=0; SPIN_FILE=""; UI_TICK=0; UI_TASK_PID=""; UI_FILE=""; UI_DIR=""; UI_TOTAL=0
case ${VC_ASCII:+no}${LC_ALL:-${LC_CTYPE:-${LANG:-}}} in
  no*) UI_SPIN=('|' '/' '-' '\'); UI_PART=('' '' '' '' '' '' '' ''); UI_FULL='#'; UI_VOID='.';;
  *[Uu][Tt][Ff]*) UI_SPIN=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏); UI_PART=('' ▏ ▎ ▍ ▌ ▋ ▊ ▉); UI_FULL=█; UI_VOID=░;;
  *) UI_SPIN=('|' '/' '-' '\'); UI_PART=('' '' '' '' '' '' '' ''); UI_FULL='#'; UI_VOID='.';;
esac
ui_mmss() { local s=$1; if (( s >= 3600 )); then printf -v UI_T '%d:%02d:%02d' $(( s / 3600 )) $(( s % 3600 / 60 )) $(( s % 60 )); else printf -v UI_T '%02d:%02d' $(( s / 60 )) $(( s % 60 )); fi; }
ui_bar() {   # $1 percent $2 width -> UI_BAR
  local p=$1 w=$2 u f r a b
  (( p < 0 )) && p=0; (( p > 100 )) && p=100
  u=$(( p * w * 8 / 100 )); f=$(( u / 8 )); r=$(( u % 8 ))
  printf -v a '%*s' "$f" ''; a=${a// /$UI_FULL}
  if (( f < w && r > 0 )) && [[ -n ${UI_PART[r]} ]]; then a+=${UI_PART[r]}; f=$(( f + 1 )); fi
  printf -v b '%*s' "$(( w - f ))" ''; UI_BAR=$a${b// /$UI_VOID}
}
ui_line() {   # $1 label $2 percent ("" = unknown) $3 extra ("a · b") : redraws ONE line that never wraps
  local label=$1 pct=$2 extra=${3:-} cols w frame
  [[ -n ${TERM_COLS:-} ]] || refresh_cols
  cols=$(( TERM_COLS - 1 )); (( cols < 24 )) && cols=24
  frame=${UI_SPIN[UI_TICK % ${#UI_SPIN[@]}]}; UI_TICK=$(( UI_TICK + 1 ))
  if [[ -z $pct ]]; then
    (( ${#label} + ${#extra} + 4 > cols )) && extra=${extra##*· }
    (( ${#label} + ${#extra} + 4 > cols )) && label=${label:0:cols - ${#extra} - 4}
    printf '\r\033[K %s%s%s %s %s%s%s' "$C_C" "$frame" "$C_0" "$label" "$C_D" "$extra" "$C_0"; return 0
  fi
  (( ${#label} > cols * 2 / 5 )) && label=${label:0:cols * 2 / 5}
  w=$(( cols / 3 )); (( w > 24 )) && w=24; (( w < 6 )) && w=6          # the bar keeps its width while the text beside it changes
  while [[ -n $extra ]] && (( ${#label} + w + ${#extra} + 11 > cols )); do      # drop the last items until the line fits
    if [[ $extra == *" · "* ]]; then extra=${extra% · *}; else extra=""; fi
  done
  ui_bar "$pct" "$w"
  printf '\r\033[K %s%s%s %s %s%s%s %3d%% %s%s%s' "$C_C" "$frame" "$C_0" "$label" "$C_G" "$UI_BAR" "$C_0" "$pct" "$C_D" "$extra" "$C_0"
}
spin_start() {   # $1 label : a moving line with the time, until spin_stop (spin_set adds percent / stage). Nests safely; only on a screen
  SPIN_DEPTH=$(( SPIN_DEPTH + 1 ))
  (( SPIN_DEPTH == 1 && ! ${SIMPLE:-0} )) && [[ -t 2 ]] || return 0
  SPIN_FILE="${TMPDIR:-${PREFIX:-}/tmp}/vcspin.$$.$RANDOM"
  : > "$SPIN_FILE" 2>/dev/null || SPIN_FILE=/dev/null
  (
    trap 'exit 0' TERM
    t0=$SECONDS; p=""; e=""
    while :; do
      if IFS='|' read -r np ne < "$SPIN_FILE" 2>/dev/null; then p=$np; e=$ne; fi
      ui_mmss $(( SECONDS - t0 )); ui_line "$1" "$p" "${e:+$e · }$UI_T"; sleep 0.2
    done
  ) >&2 &
  SPIN_PID=$!
}
spin_set() { [[ -n $SPIN_PID ]] && printf '%s|%s\n' "$1" "${2:-}" > "$SPIN_FILE" 2>/dev/null; return 0; }
spin_stop() {
  (( SPIN_DEPTH > 0 )) && SPIN_DEPTH=$(( SPIN_DEPTH - 1 ))
  (( SPIN_DEPTH == 0 )) && [[ -n $SPIN_PID ]] || return 0
  kill "$SPIN_PID" 2>/dev/null; wait "$SPIN_PID" 2>/dev/null; SPIN_PID=""
  [[ $SPIN_FILE == /dev/null ]] || rm -f -- "$SPIN_FILE"
  printf '\r\033[K' >&2
}
ui_task() {   # $1 label $2 log $3 percent-reader ("-" = none), then the command: own process group, live line, result line
  local label=$1 log=$2 reader=$3 pid rc t0=$SECONDS pct="" extra el k=0 anim=0
  shift 3
  [[ -t 1 ]] && (( ! ${SIMPLE:-0} )) && anim=1
  (( anim )) || info "  $label ..."
  set -m
  "$@" >>"$log" 2>&1 </dev/null &
  pid=$!
  set +m
  UI_TASK_PID=$pid
  while kill -0 "$pid" 2>/dev/null; do
    if (( anim )); then
      [[ $reader != - ]] && (( k % 4 == 0 )) && pct=$("$reader" "$log")
      [[ $pct =~ ^[0-9]+$ ]] || pct=""
      el=$(( SECONDS - t0 )); ui_mmss "$el"; extra=$UI_T
      if [[ -n $pct ]] && (( pct >= 3 && pct < 100 && el >= 5 )); then ui_mmss $(( el * (100 - pct) / pct )); extra="left $UI_T · $extra"; fi
      ui_line "$label" "$pct" "$extra"
    fi
    k=$(( k + 1 )); sleep 0.2
  done
  wait_pid "$pid"; rc=$?
  UI_TASK_PID=""
  ui_mmss $(( SECONDS - t0 ))
  (( anim )) && printf '\r\033[K'
  if (( rc == 0 )); then printf ' %s✔%s %s %s%s%s\n' "$C_G" "$C_0" "$label" "$C_D" "$UI_T" "$C_0"
  else printf ' %s✘%s %s %s%s%s\n' "$C_R" "$C_0" "$label" "$C_D" "$UI_T" "$C_0"; fi
  return "$rc"
}
ui_overall() {   # $1 files done $2 files total (uses BATCH_T0)
  local el=$(( SECONDS - BATCH_T0 )) p=$(( $1 * 100 / $2 )) x
  ui_bar "$p" 16; ui_mmss "$el"; x=$UI_T
  if (( $1 > 0 )); then ui_mmss $(( el * ($2 - $1) / $1 )); x+=" · left ~$UI_T"; fi
  printf '\n %sAll files%s %s%s%s %d/%d · %s\n' "$C_D" "$C_0" "$C_G" "$UI_BAR" "$C_0" "$1" "$2" "$x"
}
_pct_cmake() { local t; t=$(tail -c 4000 "$1" 2>/dev/null | grep -oE '^\[ *[0-9]+%\]|^\[[0-9]+/[0-9]+\]' | tail -n1); t=${t//[\[\] ]/}
  if [[ $t == *% ]]; then echo "${t%\%}"; elif [[ $t == */[1-9]* ]]; then echo $(( ${t%/*} * 100 / ${t#*/} )); fi; }
_pct_git()   { local t; t=$(tail -c 600 "$1" 2>/dev/null | tr '\r' '\n' | grep -E 'Receiving objects|Resolving deltas|Updating files' | tail -n1); [[ $t =~ ([0-9]+)% ]] && echo "${BASH_REMATCH[1]}"; }
_pct_size()  { local z; z=$(stat -c %s -- "$UI_FILE" 2>/dev/null) || return 0; (( UI_TOTAL > 0 )) && echo $(( z * 100 / UI_TOTAL )); }
_pct_count() { local c; c=$(find "$UI_DIR" -maxdepth 1 -name '*.png' 2>/dev/null | wc -l); (( UI_TOTAL > 0 )) && echo $(( c * 100 / UI_TOTAL )); }

# ------------------------------------------------------------------- state ---
SELECTED=()
RESULTS=()
IN_OPTS=()
VFARG=()
VENC=()
AENC=()
META=()
TMPD=""
CUR_TMP=""
BATCH_TMP=""
WAKE=0
EDUR=0
DUR=0
N_OK=0
N_FAIL=0
TOTAL_IN=0
TOTAL_OUT=0
NONINTERACTIVE=0
SIMPLE=0            # 1 = compact output (parallel mode)
LOGF=""             # per-job log file override
STATS=""            # per-job stats file (parallel mode)
RESULT_FILE=""      # per-job results file (parallel mode)
SUBFILTER=""
COMPARE_OUT=""
# --- repair & sync (v2.1)
REPAIR_ACTION=""; REPAIR_SHIFT_MS=""; REPAIR_FPS=""
REPAIR_CRF=16; REPAIR_PRESET=veryfast; REPAIR_OLDTV=0; REPAIR_STEREO=0; REPAIR_AUTO=0
STAGE_ROOT=""; STAGE_WARNED=0; OT_TMP=""; OT_DIRECT=0
# --- speed internals (v2.3)
declare -A SZC=()                 # cached sizes of source files (never of outputs)
TERM_COLS=""                      # terminal width, refreshed on resize only
THREADS_PER_JOB=0                 # 0 = encoder default; >0 = split CPU between parallel jobs
STATS_OPT=(); FPSMODE_OPT=(-vsync 0); ENCTB_OPT=(); FF_VER=""; FF_CAPS_DONE=0
AUD_COPY=0; BATCH_T0=0; CUR_TMPDIR=""; SEL_BYTES=0; FSZ=0; RATIO=0; SECS_US=0; FMT_TAG=""
SRC_AFPS=0; SRC_PIX=""; SRC_TRC=""; SRC_ACH=0; SRC_NSUBS=0; SRC_SUBBAD=0
FR_ARGS=(); FR_VF=(); FR_EXT=jpg
# --- CPU layout / pinning / sensors (v2.4). VC_* paths can be overridden for tests.
VC_SYSFS=${VC_SYSFS:-/sys/devices/system/cpu}
VC_CPUINFO=${VC_CPUINFO:-/proc/cpuinfo}
VC_THERMAL=${VC_THERMAL:-/sys/class/thermal}
CPU_DONE=0; CPU_N=0; CPU_HETERO=0; CPU_TOPO=""; CPU_SRC="none"; BIG_LIST=""; BIG_MASK=""; BIG_N=0
ORIG_MASK=""; PIN_MASK=""; PIN_N=0; PIN_LIST=""; PIN_NOTE=""; TASKSET=""; MASK_HEX=""; MASK_N=0
TEMP_C=""; TEMP_NOTE=""; FREQ_FILE=""; FREQ_PID=""; FREQ_CPUS=""; FREQ_AVG=""; FREQ_MIN=""
NOQUALITY=0; SSIM_VAL=""; NOW_US=0; CPU_MODE=0
declare -a CPU_CAP=() CPU_FREQ=() CPU_PART=() CPU_BIGIDX=()
RACE_LEN=8; TUNE_GOAL=""; TUNE_PICK=""; TUNE_WHY=""; AGE_TXT=""; TUNE_MODE=0
ASK_MEMO_DIR=""; FORCE_TARGET=""; QUEUE_MS=""; VERIFY_OK=1; VERIFY_NOTE=""; DIAG_NPROBS=-1
REPAIR_FORCE=""; REPAIR_OUTDIR=""; REPAIR_REF=""; RM_OUT=""; SETUP_LOG=""; LAB_SAMPLE=0
AENC_NAME=aac; CT_SUBS=mov_text; CT_FMT=mp4; CT_FAST=1; CT_STAGE=1; CT_HVC=1; CROP_VF=""; SRC_FIELD=""; D_FIELD=""
FV_ROOT=""; FV_REAL=""
declare -a PICKED=()
declare -a DIAG_PROBS=()
D_CTIME=""; D_TRC=""; D_NSUBS=0; D_VDUR=""; D_ADUR=""
declare -a RACE_R_NAMES=() RACE_R_SPD=() RACE_R_SZ=() RACE_R_Q=() RACE_R_TM=() FV_ALL=()

# --------------------------------------------------------- small utilities ---
fsize()     { stat -c %s -- "$1" 2>/dev/null || echo 0; }
fsize_v()    { local f=$1; if [[ -z ${SZC[$f]-} ]]; then SZC[$f]=$(stat -c %s -- "$f" 2>/dev/null || echo 0); fi; FSZ=${SZC[$f]}; }
sum_sizes()  { local f; SEL_BYTES=0; for f in "${SELECTED[@]}"; do fsize_v "$f"; SEL_BYTES=$(( SEL_BYTES + FSZ )); done; }
clear_screen() { [[ -t 1 ]] && printf '\033[H\033[2J\033[3J'; return 0; }
is_tty()    { [[ -t 0 && -t 1 ]]; }      # a real person at a real screen (never true for captured output or pipes)
pause()     { if is_tty && (( NONINTERACTIVE == 0 )); then read -r -p "Press Enter to continue..." _ || true; fi; }
refresh_cols() { local c; c=$(tput cols 2>/dev/null) || c=${COLUMNS:-44}; [[ $c =~ ^[0-9]+$ ]] || c=44; TERM_COLS=$c; }
fonts_dir() {   # best directory of ttf fonts for subtitle burn-in
  if [[ -d /system/fonts ]]; then printf '%s' /system/fonts
  elif [[ -d /usr/share/fonts ]]; then printf '%s' /usr/share/fonts
  else printf '%s' ""; fi
}
label_font() {  # a bold ttf for drawtext labels
  local c
  for c in /system/fonts/Roboto-Bold.ttf \
           /usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf \
           /usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf; do
    [[ -f $c ]] && { printf '%s' "$c"; return 0; }
  done
  return 1
}
human() {   # bytes -> "1.5 GB" / "12.3 MB" / "800 KB" (pure bash, no forks)
  local b=${1:-0} x
  [[ $b =~ ^[0-9]+$ ]] || b=0
  if   (( b >= 1073741824 )); then x=$(( (b * 100 + 536870912) / 1073741824 )); printf '%d.%02d GB' $(( x / 100 )) $(( x % 100 ))
  elif (( b >= 1048576 ));    then x=$(( (b * 10 + 524288) / 1048576 ));        printf '%d.%d MB' $(( x / 10 )) $(( x % 10 ))
  elif (( b < 1024 )); then printf '%d B' "$b"
  else printf '%d KB' $(( (b + 512) / 1024 )); fi
}
fmt_time() {   # seconds -> hh:mm:ss (pure bash)
  local s=${1%%.*}
  [[ $s =~ ^[0-9]+$ ]] || s=0
  printf '%02d:%02d:%02d' $(( s / 3600 )) $(( s % 3600 / 60 )) $(( s % 60 ))
}
pretty() {
  local p=$1 sh="$HOME/storage/shared"
  if [[ $p == "$sh"* ]]; then p="/sdcard${p#"$sh"}"; fi
  printf '%s' "$p"
}
trunc() {
  local m=$(( ${TERM_COLS:-44} - 15 ))
  (( m < 12 )) && m=12
  if (( ${#1} > m )); then printf '%s…' "${1:0:m-1}"; else printf '%s' "$1"; fi
}
to_sec() {   # "90" | "1:30" | "0:01:30.5"  ->  seconds (millisecond precision)
  [[ $1 =~ ^([0-9]+:){0,2}[0-9]+(\.[0-9]+)?$ ]] || return 1
  awk -F: '{ if (NF==3) v=$1*3600+$2*60+$3; else if (NF==2) v=$1*60+$2; else v=$1
             s=sprintf("%.3f", v); sub(/0+$/, "", s); sub(/\.$/, "", s); print s }' <<<"$1"
}
secs_us() {   # "12.345" -> SECS_US=12345000 (integer microseconds, no forks)
  local s=${1:-0} i f
  i=${s%%.*}; f=""; [[ $s == *.* ]] && f=${s#*.}
  [[ $i =~ ^[0-9]+$ ]] || i=0
  f=${f}000000; f=${f:0:6}
  [[ $f =~ ^[0-9]+$ ]] || f=0
  SECS_US=$(( 10#$i * 1000000 + 10#$f ))
}
ratio_dec() {   # "30000/1001" | "25" , decimals(2|3) -> RATIO="29.97" (no forks)
  local r=$1 n d sc=${2:-2} pw=100
  (( sc == 3 )) && pw=1000
  if [[ $r == */* ]]; then n=${r%/*}; d=${r#*/}; else n=$r; d=1; fi
  if ! [[ $n =~ ^[0-9]+$ && $d =~ ^[0-9]+$ ]]; then RATIO=0; return; fi
  if (( d == 0 )); then RATIO=$n; return; fi
  local x=$(( (n * pw + d / 2) / d ))
  printf -v RATIO '%d.%0*d' $(( x / pw )) "$sc" $(( x % pw ))
}
ask() {
  local p=$1 d=${2:-} a mk=""
  if [[ -n $ASK_MEMO_DIR ]]; then               # batch tools: reuse the first answer for every file
    mk="$ASK_MEMO_DIR/${p//[^A-Za-z0-9]/_}"; mk=${mk:0:240}
    if [[ -f $mk ]]; then printf '%s' "$(<"$mk")"; return 0; fi
  fi
  if [[ -n $d ]]; then
    read -r -p "$p [$d]: " a || { printf '%s' "$d"; return 0; }      # no input at all (EOF): take the default
    a=${a:-$d}
  else
    read -r -p "$p: " a || exit 0
  fi
  [[ -n $mk ]] && printf '%s' "$a" > "$mk"
  printf '%s' "$a"
}
ask_int() {   # prompt min max default
  local a
  while true; do
    a=$(ask "$1 ($2-$3)" "$4")
    if [[ $a =~ ^[0-9]+$ ]] && (( a >= $2 && a <= $3 )); then printf '%s' "$a"; return; fi
    err "Enter a number between $2 and $3." >&2
  done
}
yesno() {     # prompt default(y|n)
  local a
  if [[ -n $ASK_MEMO_DIR && $1 == Open* ]]; then [[ ${2:-y} == y* ]]; return; fi   # never open files in a batch
  a=$(ask "$1 (y/n)" "${2:-y}")
  [[ ${a,,} == y* ]]
}

# ============================================ CPU LAYOUT & PINNING (v2.4)
# Phones mix fast and slow cores. The encoder splits its work evenly, so one slow
# core can hold every other thread back. vc finds the fast cores and (when Android
# allows it) restricts ffmpeg to them. Everything is best-effort: if a sysfs file
# or taskset is not available, vc simply runs on all cores like before.
idx_ranges() {   # sorted indexes -> "0-3,5"
  local out="" start="" prev="" cur
  for cur in "$@"; do
    if [[ -z $start ]]; then start=$cur; prev=$cur; continue; fi
    if (( cur == prev + 1 )); then prev=$cur; continue; fi
    if (( start == prev )); then out+="${out:+,}$start"; else out+="${out:+,}$start-$prev"; fi
    start=$cur; prev=$cur
  done
  if [[ -n $start ]]; then if (( start == prev )); then out+="${out:+,}$start"; else out+="${out:+,}$start-$prev"; fi; fi
  printf '%s' "$out"
}
mask_of_list() {   # "4-7,2" -> MASK_HEX / MASK_N
  local part a b i m=0 n=0
  local -a parts
  IFS=',' read -ra parts <<<"$1"
  for part in "${parts[@]}"; do
    if [[ $part =~ ^([0-9]+)-([0-9]+)$ ]]; then a=${BASH_REMATCH[1]}; b=${BASH_REMATCH[2]}
    elif [[ $part =~ ^[0-9]+$ ]]; then a=$part; b=$part
    else return 1; fi
    (( a <= b && b < 62 )) || return 1
    for (( i = a; i <= b; i++ )); do
      if (( ! (m & (1 << i)) )); then m=$(( m | (1 << i) )); n=$(( n + 1 )); fi
    done
  done
  (( n > 0 )) || return 1
  printf -v MASK_HEX '%x' "$m"; MASK_N=$n
}
find_taskset() {
  [[ -n $TASKSET ]] && return 0
  TASKSET=$(command -v taskset 2>/dev/null)
  [[ -z $TASKSET && -x /system/bin/taskset ]] && TASKSET=/system/bin/taskset
  [[ -n $TASKSET ]]
}
get_affinity() {   # hex mask of THIS shell (children inherit it), "" if unknown
  local out
  find_taskset || return 1
  out=$("$TASKSET" -p $$ 2>/dev/null) || return 1
  out=${out##*[: ]}; out=${out#0x}
  [[ $out =~ ^[0-9a-fA-F]+$ ]] || return 1
  printf '%x' "$(( 16#$out ))"
}
set_affinity() {   # hex mask -> 0 = applied and confirmed
  local want got
  find_taskset || return 1
  "$TASKSET" -p "$1" $$ >/dev/null 2>&1 || return 1
  want=$(( 16#$1 )); got=$(get_affinity) || return 1
  (( 16#$got == want ))
}

detect_cpu() {   # CPU_N, CPU_TOPO, CPU_HETERO, BIG_LIST/BIG_MASK/BIG_N, CPU_SRC
  (( CPU_DONE )) && return 0
  CPU_DONE=1
  local d i on cap fq maxi=-1 n=0 mx=0 thr j line cur a b ok_cap=1 ok_fq=1 metric="none" run_a run_b run_m tag
  local -a seen=() M=() isbig=()
  CPU_CAP=(); CPU_FREQ=(); CPU_PART=(); CPU_BIGIDX=()
  BIG_LIST=""; BIG_MASK=""; BIG_N=0; CPU_HETERO=0; CPU_TOPO=""; CPU_SRC="none"
  for d in "$VC_SYSFS"/cpu[0-9]*; do
    [[ -d $d ]] || continue
    i=${d##*/cpu}; [[ $i =~ ^[0-9]+$ ]] || continue
    on=1; [[ -r $d/online ]] && { read -r on < "$d/online"; } 2>/dev/null
    [[ $on == 0 ]] && continue
    cap=""; fq=""
    [[ -r $d/cpu_capacity ]] && { read -r cap < "$d/cpu_capacity"; } 2>/dev/null
    [[ -r $d/cpufreq/cpuinfo_max_freq ]] && { read -r fq < "$d/cpufreq/cpuinfo_max_freq"; } 2>/dev/null
    if [[ -z $fq && -r $d/cpufreq/scaling_max_freq ]]; then { read -r fq < "$d/cpufreq/scaling_max_freq"; } 2>/dev/null; fi
    [[ $cap =~ ^[0-9]+$ ]] || { cap=""; ok_cap=0; }
    [[ $fq  =~ ^[0-9]+$ ]] || { fq="";  ok_fq=0; }
    CPU_CAP[i]=$cap; CPU_FREQ[i]=$fq; seen[i]=1; n=$(( n + 1 )); (( i > maxi )) && maxi=$i
  done
  CPU_N=$n
  if (( n == 0 )); then
    CPU_N=$(nproc --all 2>/dev/null || nproc 2>/dev/null || echo 0); [[ $CPU_N =~ ^[0-9]+$ ]] || CPU_N=0
    return 0
  fi
  # which number tells fast from slow? capacity (best) > max frequency > CPU part
  if   (( ok_cap )); then metric=cap;  thr=60; CPU_SRC="cpu_capacity"
  elif (( ok_fq  )); then metric=freq; thr=80; CPU_SRC="max frequency"
  fi
  if [[ $metric != none ]]; then
    for (( i = 0; i <= maxi; i++ )); do
      [[ -n ${seen[i]-} ]] || continue
      if [[ $metric == cap ]]; then M[i]=${CPU_CAP[i]}; else M[i]=${CPU_FREQ[i]}; fi
      (( M[i] > mx )) && mx=${M[i]}
    done
    for (( i = 0; i <= maxi; i++ )); do
      [[ -n ${seen[i]-} ]] || continue
      if (( M[i] * 100 >= mx * thr )); then isbig[i]=1; else isbig[i]=0; fi
    done
  elif [[ -r $VC_CPUINFO ]]; then
    cur=""
    while IFS= read -r line; do
      case $line in
        processor*) cur=${line##*: };;
        "CPU part"*) [[ $cur =~ ^[0-9]+$ ]] && CPU_PART[cur]=${line##*: };;
      esac
    done < "$VC_CPUINFO"
    local littles=0 bigs=0 unk=0 prt
    for (( i = 0; i <= maxi; i++ )); do
      [[ -n ${seen[i]-} ]] || continue
      prt=${CPU_PART[i]-}
      [[ -n $prt ]] || { unk=1; continue; }
      case ${prt,,} in
        0xd01|0xd02|0xd03|0xd04|0xd05|0xd46|0xd80|0xc05|0xc07) isbig[i]=0; littles=$(( littles + 1 ));;
        *) isbig[i]=1; bigs=$(( bigs + 1 ));;
      esac
    done
    if (( unk )); then return 0; fi
    CPU_SRC="CPU part"; metric=part
  else
    return 0
  fi
  for (( i = 0; i <= maxi; i++ )); do
    [[ -n ${seen[i]-} ]] || continue
    if [[ ${isbig[i]} == 1 ]]; then CPU_BIGIDX+=("$i"); else CPU_HETERO=1; fi
  done
  (( ${#CPU_BIGIDX[@]} == 0 )) && { CPU_HETERO=0; return 0; }
  BIG_N=${#CPU_BIGIDX[@]}; BIG_LIST=$(idx_ranges "${CPU_BIGIDX[@]}")
  mask_of_list "$BIG_LIST" && BIG_MASK=$MASK_HEX
  # topology text: runs of identical cores
  run_a=""; run_m=""
  for (( i = 0; i <= maxi + 1; i++ )); do
    if (( i <= maxi )) && [[ -z ${seen[i]-} ]]; then continue; fi
    if (( i <= maxi )); then
      if [[ $metric == cap ]]; then cur="${CPU_CAP[i]}|${CPU_FREQ[i]}"; elif [[ $metric == freq ]]; then cur="${CPU_FREQ[i]}"; else cur="${CPU_PART[i]}"; fi
    else cur="<end>"; fi
    if [[ -n $run_a && $cur != "$run_m" ]]; then
      tag=""
      if [[ -n ${CPU_FREQ[run_b]} ]]; then local f10=$(( (CPU_FREQ[run_b] + 5000) / 10000 )); printf -v tag '%d.%02d GHz' $(( f10 / 100 )) $(( f10 % 100 ))
      elif [[ -n ${CPU_CAP[run_b]} ]]; then tag="cap ${CPU_CAP[run_b]}"
      else tag="part ${CPU_PART[run_b]-?}"; fi
      if (( CPU_HETERO )); then if [[ ${isbig[run_b]} == 1 ]]; then tag+=" big"; else tag+=" little"; fi; fi
      if (( run_a == run_b )); then CPU_TOPO+="${CPU_TOPO:+ | }cpu$run_a $tag"; else CPU_TOPO+="${CPU_TOPO:+ | }cpu$run_a-$run_b $tag"; fi
      run_a=""
    fi
    if (( i <= maxi )); then
      if [[ -z $run_a ]]; then run_a=$i; run_m=$cur; fi
      run_b=$i
    fi
  done
  return 0
}

apply_cores() {   # CORES setting -> pin this process (children inherit). Sets PIN_* ; never fatal
  local list=""
  PIN_MASK=""; PIN_N=0; PIN_LIST=""; PIN_NOTE=""
  [[ -z $ORIG_MASK ]] && ORIG_MASK=$(get_affinity 2>/dev/null)
  case $CORES in
    all) PIN_NOTE="all cores (CORES=all)"; return 0;;
    auto)
      detect_cpu
      if (( ! CPU_HETERO )) || [[ -z $BIG_LIST ]]; then
        if (( CPU_N > 0 )) && [[ $CPU_SRC != none ]]; then PIN_NOTE="all cores (all cores are equally fast)"
        else PIN_NOTE="all cores (could not tell big from little cores)"; fi
        return 0
      fi
      list=$BIG_LIST;;
    *) list=$CORES;;
  esac
  if ! find_taskset; then PIN_NOTE="all cores (taskset not found - pkg install util-linux)"; return 1; fi
  if ! mask_of_list "$list"; then PIN_NOTE="all cores (bad core list '$list')"; return 1; fi
  if set_affinity "$MASK_HEX"; then
    PIN_MASK=$MASK_HEX; PIN_N=$MASK_N; PIN_LIST=$list
    PIN_NOTE="pinned to cores $list"
    return 0
  fi
  PIN_NOTE="all cores (Android refused pinning to $list)"
  return 1
}
reapply_cores() {   # after a settings change: undo the old pin, apply the new one
  [[ -n $ORIG_MASK ]] && set_affinity "$ORIG_MASK" >/dev/null 2>&1
  apply_cores >/dev/null 2>&1
  calc_threads 1
}

read_temp() {   # TEMP_C = hottest CPU/SoC thermal sensor in C (or battery temp via Termux:API), "" if unreadable
  local z v ty cpu_best=-1 all_best=-1
  TEMP_C=""; TEMP_NOTE=""
  for z in "$VC_THERMAL"/thermal_zone*; do
    [[ -r $z/temp ]] || continue
    v=""; { read -r v < "$z/temp"; } 2>/dev/null
    [[ $v =~ ^-?[0-9]+$ ]] || continue
    if (( v > 1000 || v < -1000 )); then v=$(( v / 1000 )); fi
    (( v < 10 || v > 150 )) && continue
    ty=""; { read -r ty < "$z/type"; } 2>/dev/null; ty=${ty,,}
    case $ty in
      *bat*|*chg*|*charg*|*usb*|*modem*|*wifi*|*nand*|*flash*|*xo*|*camera*|*display*|*quiet*|*case*) continue;;
    esac
    (( v > all_best )) && all_best=$v
    case $ty in *cpu*|*soc*|*cluster*|*tsens*|*big*|*mid*|*little*|*apss*|*mtk*) (( v > cpu_best )) && cpu_best=$v;; esac
  done
  if   (( cpu_best >= 0 )); then TEMP_C=$cpu_best
  elif (( all_best >= 0 )); then TEMP_C=$all_best
  elif command -v termux-battery-status >/dev/null 2>&1; then
    v=$(timeout 3 termux-battery-status 2>/dev/null | sed -n 's/.*"temperature": *\(-\{0,1\}[0-9]*\).*/\1/p' | head -n1)
    if [[ $v =~ ^[0-9]+$ ]]; then TEMP_C=$v; TEMP_NOTE=" (battery)"; fi
  fi
}
freq_sample_start() {   # samples the clock of FREQ_CPUS once a second in the background
  local i any=0
  FREQ_FILE=""; FREQ_PID=""
  [[ -n $FREQ_CPUS ]] || return 0
  for i in $FREQ_CPUS; do [[ -r $VC_SYSFS/cpu$i/cpufreq/scaling_cur_freq ]] && any=1; done
  (( any )) || return 0
  FREQ_FILE=$(mktemp) || { FREQ_FILE=""; return 0; }
  (
    local s c m f k
    while :; do
      s=0; c=0; m=0
      for k in $FREQ_CPUS; do
        f=""; { read -r f < "$VC_SYSFS/cpu$k/cpufreq/scaling_cur_freq"; } 2>/dev/null
        [[ $f =~ ^[0-9]+$ ]] || continue
        s=$(( s + f )); c=$(( c + 1 )); if (( m == 0 || f < m )); then m=$f; fi
      done
      (( c > 0 )) && echo "$(( s / c )) $m" >> "$FREQ_FILE"
      sleep 1
    done
  ) >/dev/null 2>&1 &
  FREQ_PID=$!
}
freq_sample_stop() {   # FREQ_AVG / FREQ_MIN in MHz ("" = could not read)
  local a m n=0 sa=0 mm=0
  FREQ_AVG=""; FREQ_MIN=""
  if [[ -n $FREQ_PID ]]; then kill "$FREQ_PID" 2>/dev/null; wait_pid "$FREQ_PID"; fi
  FREQ_PID=""
  if [[ -n $FREQ_FILE && -s $FREQ_FILE ]]; then
    while read -r a m; do
      sa=$(( sa + a )); n=$(( n + 1 )); if (( mm == 0 || m < mm )); then mm=$m; fi
    done < "$FREQ_FILE"
    if (( n > 0 )); then FREQ_AVG=$(( sa / n / 1000 )); FREQ_MIN=$(( mm / 1000 )); fi
  fi
  [[ -n $FREQ_FILE ]] && rm -f -- "$FREQ_FILE"
  FREQ_FILE=""
}
race_cpus() {   # which CPUs to watch: the pinned ones, else all
  local i
  FREQ_CPUS=""
  detect_cpu
  if [[ -n $PIN_LIST ]]; then
    local part a b; local -a parts
    IFS=',' read -ra parts <<<"$PIN_LIST"
    for part in "${parts[@]}"; do
      if [[ $part =~ ^([0-9]+)-([0-9]+)$ ]]; then a=${BASH_REMATCH[1]}; b=${BASH_REMATCH[2]}; else a=$part; b=$part; fi
      for (( i = a; i <= b; i++ )); do FREQ_CPUS+="$i "; done
    done
  else
    for d in "$VC_SYSFS"/cpu[0-9]*; do i=${d##*/cpu}; [[ $i =~ ^[0-9]+$ ]] && FREQ_CPUS+="$i "; done
  fi
}
device_report() {
  local sensors="" tmp
  detect_cpu
  printf '\n%s== CPU & sensors ==%s\n' "$C_B" "$C_0"
  if [[ -n $CPU_TOPO ]]; then
    printf '  Cores   : %s total\n' "$CPU_N"
    printf '            %s\n' "$CPU_TOPO"
    printf '            %s(told apart by: %s)%s\n' "$C_D" "$CPU_SRC" "$C_0"
  else
    printf '  Cores   : %s (layout could not be read - Android hides it)\n' "$CPU_N"
  fi
  if (( CPU_HETERO )); then printf '  Fast    : cores %s (%s of %s)\n' "$BIG_LIST" "$BIG_N" "$CPU_N"; fi
  printf '  Pinning : %s  [setting: %s]\n' "${PIN_NOTE:-not applied}" "$CORES"
  if (( THREADS > 0 )); then printf '  Threads : fixed at %s\n' "$THREADS"
  elif (( PIN_N > 0 )); then printf '  Threads : auto (%s = number of pinned cores)\n' "$PIN_N"
  else printf '  Threads : auto (encoder decides)\n'; fi
  read_temp
  if [[ -n $TEMP_C ]]; then sensors="temperature ${TEMP_C}°C${TEMP_NOTE}"; else sensors="temperature NOT readable"; fi
  race_cpus
  freq_sample_start
  if [[ -n $FREQ_FILE ]]; then sensors+=", CPU clock readable"; else sensors+=", CPU clock NOT readable"; fi
  freq_sample_stop
  printf '  Sensors : %s\n' "$sensors"
}
detect_ff_caps() {   # once per run (call it in the parent so parallel jobs inherit it)
  (( FF_CAPS_DONE )) && return 0
  FF_CAPS_DONE=1; STATS_OPT=(); FPSMODE_OPT=(-vsync 0); ENCTB_OPT=(); FF_VER=""
  local v maj min
  v=$(ffmpeg -version 2>/dev/null | head -n1)
  v=${v#ffmpeg version }; v=${v#[nN]}; FF_VER=${v%% *}
  if [[ $v =~ ^([0-9]+)\.([0-9]+) ]]; then
    maj=${BASH_REMATCH[1]}; min=${BASH_REMATCH[2]}
    (( maj > 4 || (maj == 4 && min >= 4) )) && STATS_OPT=(-stats_period 1)
    (( maj > 5 || (maj == 5 && min >= 1) )) && FPSMODE_OPT=(-fps_mode passthrough)
    # microsecond encoder time base: without it, millisecond timestamps (MKV/WebM, odd
    # frame rates) collide after rounding and the image muxer silently DROPS frames
    (( maj > 4 || (maj == 4 && min >= 3) )) && ENCTB_OPT=(-enc_time_base 1:1000000)
  else   # git / nightly build: assume modern
    STATS_OPT=(-stats_period 1); FPSMODE_OPT=(-fps_mode passthrough); ENCTB_OPT=(-enc_time_base 1:1000000)
  fi
}
calc_threads() {   # $1 = parallel jobs -> THREADS_PER_JOB (0 = encoder default)
  local n=${1:-1} c=0
  if (( THREADS > 0 )); then c=$THREADS                    # fixed budget from --threads / Settings 25
  elif (( PIN_N > 0 )); then c=$PIN_N                      # one thread per pinned core
  elif (( n > 1 )); then                                    # parallel jobs: split the CPU
    c=$(nproc 2>/dev/null || echo 4); [[ $c =~ ^[0-9]+$ ]] || c=4
  fi
  if (( c > 0 )); then THREADS_PER_JOB=$(( (c + n - 1) / n )); else THREADS_PER_JOB=0; fi
}
FF_ENCODERS=""
have_enc() { [[ -n $FF_ENCODERS ]] || FF_ENCODERS=$(ffmpeg -hide_banner -encoders 2>/dev/null); grep -qw -- "$1" <<<"$FF_ENCODERS"; }
hw_encoder_name() { case $CODEC in hw265) echo hevc_mediacodec;; hw264) echo h264_mediacodec;; esac; }

# ----------------------------------------------------------------- presets ---
preset_desc() {
  case $1 in
    balanced) echo "H.265, CRF 26, 720p, fast encoder - best all-round (default)";;
    quality)  echo "H.265, CRF 21, original resolution - near-transparent";;
    small)    echo "H.265, CRF 30, 480p, 30 fps - small files";;
    tiny)     echo "H.265, CRF 33, 360p, 24 fps - smallest, for sharing";;
    social)   echo "H.264, 720p, 30 fps - fast, plays everywhere (chat apps)";;
    compat)   echo "H.264, CRF 23, original resolution - max compatibility";;
    fast)     echo "H.264 veryfast, 720p - quick encode for slow phones";;
    turbo)    echo "H.265 veryfast, CRF 28, 720p - fastest H.265, good quality";;
    target)   echo "H.265 two-pass, 720p, ~95 MB (change size in Settings)";;
    hardware) echo "Phone's hardware H.265 encoder - very fast, experimental";;
    av1)      echo "AV1 (SVT-AV1) - next-gen, ~30% smaller than H.265";;
    web)      echo "VP9 + Opus in WebM, 720p - websites, Chrome/Firefox";;
  esac
}
apply_preset() {
  PRESET_NAME=$1
  CODEC=x265; CRF=26; VBR=1800; SPEED=fast; HEIGHT=720; FPS=0
  AUDIO=aac; ABR=96; TARGET_MB=0
  case $1 in
    balanced) ;;
    quality)  CRF=21; SPEED=medium; HEIGHT=0; ABR=128;;
    small)    CRF=30; HEIGHT=480; FPS=30; ABR=64;;
    tiny)     CRF=33; SPEED=faster; HEIGHT=360; FPS=24; ABR=48;;
    social)   CODEC=x264; CRF=26; SPEED=veryfast; FPS=30;;
    compat)   CODEC=x264; CRF=23; SPEED=fast; HEIGHT=0; ABR=128;;
    fast)     CODEC=x264; CRF=28; SPEED=veryfast;;
    turbo)    CRF=28; SPEED=veryfast;;
    target)   TARGET_MB=95;;
    hardware) CODEC=hw265;;
    av1)      CODEC=av1; CRF=34;;
    web)      CODEC=vp9; CRF=34; SPEED=veryfast;;
    *) return 1;;
  esac
}
set_defaults() {
  apply_preset balanced
  DENOISE=0; STRIP_META=0; OUTDIR=""; SUFFIX="_compressed"
  DELETE_ORIG=0; TRIM_START=""; TRIM_END=""
  PARALLEL_JOBS=1; KEEP_SUBS=1; SUB_MODE="soft"; SUB_FILE=""
  SUB_LANG="fa"; SUB_SIZE=24; SUB_COLOR="&H00FFFFFF"
  OUT_EXT="mp4"; FINISH_ACTION="menu"
  SKIP_DONE=0; FRAME_FMT="jpg"; FRAME_Q=2; FRAME_STEP=1; FRAME_H=0; SCALER="bicubic"; CORES="all"; THREADS=0; DEINT=1; AUTOCROP=0
}

# ------------------------------------------------------ settings & profiles ---
write_settings() { local v; for v in $SETTING_VARS; do printf '%s=%q\n' "$v" "${!v}"; done > "$1"; }
save_settings()  { write_settings "$CONF"; }
save_one() {   # $1 variable name: remember ONE setting, without saving the other (temporary) changes of this session
  local tmp="$CONF.$$"
  mkdir -p "$CONF_DIR"
  { [[ -f $CONF ]] && grep -v "^$1=" "$CONF"; printf '%s=%q\n' "$1" "${!1}"; } > "$tmp" && mv -f -- "$tmp" "$CONF"
}
load_conf()      { [[ -f $1 ]] && source "$1"; return 0; }

# ------------------------------------------------------------------ labels ---
codec_label() {
  case $CODEC in
    x265)  echo "H.265 / HEVC (libx265)";;
    x264)  echo "H.264 / AVC (libx264)";;
    av1)   echo "AV1 (SVT-AV1) - next-gen";;
    vp9)   echo "VP9 (libvpx-vp9) - WebM / web";;
    hw265) echo "H.265 hardware (MediaCodec, experimental)";;
    hw264) echo "H.264 hardware (MediaCodec, experimental)";;
  esac
}
vp9_cpu() {   # x265-style speed names -> libvpx-vp9 cpu-used (0 slowest .. 5 fastest useful)
  case $SPEED in
    veryslow) echo 0;; slower|slow) echo 1;; medium) echo 2;; fast) echo 3;;
    faster|veryfast) echo 4;; *) echo 5;;
  esac
}
svt_preset_num() {   # map x265-style speed names to SVT-AV1 preset numbers
  case $SPEED in
    ultrafast)          echo 11;;
    superfast|veryfast) echo 10;;
    faster)             echo 9;;
    fast)               echo 8;;
    medium)             echo 7;;
    slow)               echo 6;;
    slower)             echo 4;;
    veryslow)           echo 3;;
    *)                  echo 8;;
  esac
}
mode_label() {
  if (( TARGET_MB > 0 )); then echo "Target size ~${TARGET_MB} MB (two-pass)"
  elif [[ $CODEC == hw* ]]; then echo "Bitrate ${VBR} kbps"
  else echo "CRF $CRF (lower = better quality)"; fi
}
res_label()     { if (( HEIGHT > 0 )); then echo "max ${HEIGHT}p (never upscaled)"; else echo "keep original"; fi; }
fps_label()     { if (( FPS > 0 )); then echo "max $FPS fps"; else echo "keep original"; fi; }
audio_label()   { case $AUDIO in copy) echo "copy (no re-encode)";; none) echo "remove audio";; *) echo "AAC ${ABR} kbps";; esac; }
denoise_label() { case $DENOISE in 1) echo light;; 2) echo medium;; 3) echo strong;; *) echo off;; esac; }
yn_label()      { if (( $1 )); then echo yes; else echo no; fi; }
out_label()     { if [[ -n $OUTDIR ]]; then pretty "$OUTDIR"; else echo "same folder as source"; fi; }
trim_label() {
  if [[ -n $TRIM_START || -n $TRIM_END ]]; then
    local e="end"; [[ -n $TRIM_END ]] && e="${TRIM_END}s"
    echo "${TRIM_START:-0}s -> $e"
  else echo off; fi
}
sub_mode_label() {
  case $SUB_MODE in
    soft) echo "embed matching .srt (soft)";;
    burn) echo "burn .srt into the picture";;
    *) echo off;;
  esac
}
sub_style_label() {
  local col=white
  [[ $SUB_COLOR == "&H0000FFFF" ]] && col=yellow
  echo "size $SUB_SIZE, $col"
}
finish_label() {
  case $FINISH_ACTION in
    summary) echo "summary only";;
    open)    echo "summary + open first output";;
    *)       echo "results menu (open / compare)";;
  esac
}
plan_line() {
  local r="orig"; (( HEIGHT > 0 )) && r="<=${HEIGHT}p"
  local m="CRF $CRF"
  (( TARGET_MB > 0 )) && m="~${TARGET_MB}MB"
  [[ $CODEC == hw* && $TARGET_MB -eq 0 ]] && m="${VBR}k"
  echo "$CODEC | $m | $r | $(audio_label)"
}

# --------------------------------------------------------------- probing -----
probe() {   # one ffprobe call -> DUR + SRC_* (video, audio, subtitle info)
  local f=$1 line kv k v ctype codec w h rfr afr br pix trc ach dur fo
  local vdone=0 adone=0
  local -a P
  DUR=""; SRC_VCODEC=""; SRC_W=""; SRC_H=""; SRC_FPS=0; SRC_AFPS=0; SRC_VBR=""; SRC_PIX=""; SRC_TRC=""; SRC_FIELD=""
  SRC_ACODEC=""; SRC_ABR=""; SRC_ACH=0; SRC_NSUBS=0; SRC_SUBBAD=0
  [[ -f $f ]] || { err "Not a file: $f"; return 1; }
  while IFS= read -r line; do
    ctype=""; codec=""; w=""; h=""; rfr=""; afr=""; br=""; pix=""; trc=""; ach=""; dur=""; fo=""
    IFS='|' read -ra P <<<"$line"
    for kv in "${P[@]:1}"; do
      k=${kv%%=*}; v=${kv#*=}
      case $k in
        field_order)     fo=$v;;
        codec_type)      ctype=$v;;
        codec_name)      codec=$v;;
        width)           w=$v;;
        height)          h=$v;;
        r_frame_rate)    rfr=$v;;
        avg_frame_rate)  afr=$v;;
        bit_rate)        br=$v;;
        pix_fmt)         pix=$v;;
        color_transfer)  trc=$v;;
        channels)        ach=$v;;
        duration)        dur=$v;;
      esac
    done
    case ${P[0]} in
      format) DUR=$dur;;
      stream)
        case $ctype in
          video)
            if (( ! vdone )); then
              vdone=1; SRC_VCODEC=$codec; SRC_W=$w; SRC_H=$h; SRC_PIX=$pix; SRC_TRC=$trc; SRC_FIELD=$fo
              ratio_dec "$rfr" 2; SRC_FPS=$RATIO
              ratio_dec "$afr" 3; SRC_AFPS=$RATIO
              [[ $br =~ ^[0-9]+$ ]] && SRC_VBR=$(( br / 1000 ))
            fi;;
          audio)
            if (( ! adone )); then
              adone=1; SRC_ACODEC=$codec
              [[ $br =~ ^[0-9]+$ ]] && SRC_ABR=$(( br / 1000 ))
              [[ $ach =~ ^[0-9]+$ ]] && SRC_ACH=$ach
            fi;;
          subtitle)
            SRC_NSUBS=$(( SRC_NSUBS + 1 ))
            case $codec in subrip|srt|ass|ssa|mov_text|webvtt|text|stl) ;; *) SRC_SUBBAD=1;; esac;;
        esac;;
    esac
  done < <(ffprobe -v error -show_entries \
    'format=duration:stream=codec_type,codec_name,width,height,r_frame_rate,avg_frame_rate,bit_rate,pix_fmt,color_transfer,channels,field_order' \
    -of compact -- "$f" 2>/dev/null)
  [[ $DUR =~ ^[0-9]+(\.[0-9]+)?$ ]] || { err "Cannot read duration: $(basename -- "$f")"; return 1; }
  [[ -n $SRC_VCODEC ]] || { err "No video stream: $(basename -- "$f")"; return 1; }
  return 0
}

# -------------------------------------------------------- subtitle probing ---
count_subs() {   # number of subtitle streams
  ffprobe -v error -select_streams s -show_entries stream=index -of csv=p=0 -- "$1" 2>/dev/null | awk 'END{print NR}'
}
sub_codecs_ok() {   # 0 = all text-based (safe to copy), 1 = bitmap subs present
  local c bad=0
  while IFS= read -r c; do
    case $c in
      subrip|srt|ass|ssa|mov_text|webvtt|text|stl) ;;
      *) bad=1;;
    esac
  done < <(ffprobe -v error -select_streams s -show_entries stream=codec_name -of csv=p=0 -- "$1" 2>/dev/null)
  return $bad
}
find_srt() {   # $1 video [$2 "ask"] -> echoes the .srt that sits next to it (exact name first). With "ask" and several, shows a numbered list.
  local dir base gb cands=() i c
  dir=$(dirname -- "$1"); base=$(basename -- "$1"); base=${base%.*}
  gb=$(printf '%s' "$base" | sed 's/[][*?\\]/\\&/g')      # a name like "Movie [1080p]" must not be read as a wildcard pattern
  mapfile -t cands < <(find "$dir" -maxdepth 1 -type f \( -iname "$gb.srt" -o -iname "$gb.*.srt" \) -printf '%p\n' 2>/dev/null | sort)
  (( ${#cands[@]} == 0 )) && return 1
  (( ${#cands[@]} == 1 )) && { printf '%s' "${cands[0]}"; return 0; }
  if [[ ${2:-} != ask ]] || ! is_tty; then   # no questions where nobody can answer: the exact-name file wins, else the first
    for c in "${cands[@]}"; do [[ ${c,,} == "${dir,,}/${base,,}.srt" ]] && { printf '%s' "$c"; return 0; }; done
    printf '%s' "${cands[0]}"; return 0
  fi
  echo "  Several subtitle files sit next to the video:" >&2
  for i in "${!cands[@]}"; do printf ' %2d) %s\n' $(( i + 1 )) "$(basename -- "${cands[i]}")" >&2; done
  c=$(ask "Number" "1")
  if [[ $c =~ ^[0-9]+$ ]] && (( c >= 1 && c <= ${#cands[@]} )); then printf '%s' "${cands[c-1]}"; return 0; fi
  return 1
}

# ---------------------------------------------------------------- subtitle finder (like the video finder)
FS_ALL=()
FIND_LINE=$'^[0-9]+(\\.[0-9]+)?\t[0-9]+\t/'     # "time<TAB>size<TAB>/path" and nothing else
fs_scan() {   # one pass over the phone's shared storage -> FS_ALL ("epoch<TAB>size<TAB>path", newest first)
  local line
  fv_root
  FS_ALL=()
  printf '  %sLooking for subtitle files on your phone...%s' "$C_D" "$C_0"
  while IFS= read -r line; do
    [[ $line =~ $FIND_LINE ]] && FS_ALL+=("$line")
  done < <(timeout 120 find -H "$FV_ROOT" -maxdepth 9 \
      \( -name '.*' -o -iname cache -o -iname thumbnails -o -path '*/Android/data' -o -path '*/Android/obb' \) -prune -o \
      -type f -iname '*.srt' -size +10c -printf '%T@\t%s\t%p\n' 2>/dev/null | sort -rn)
  printf '\r\033[K'
}
find_subs() {   # $1 = the video the subtitle is for (optional) -> PICK_RESULT ; rc 1 = cancelled
  # newest .srt files of the whole phone, the ones named like the video first (marked *); type a word to search
  local vid=${1:-} nb="" page=0 per=8 q="" ans i tot first last line mt rest size path nm nn lbl dir mark
  local -a view=() top=() others=()
  PICK_RESULT=""
  if [[ -n $vid ]]; then nb=${vid##*/}; nb=${nb%.*}; nb=${nb,,}; nb=${nb//[^[:alnum:]]/}; fi
  (( ${#FS_ALL[@]} )) || fs_scan
  while true; do
    top=(); others=()
    for line in "${FS_ALL[@]}"; do
      rest=${line#*$'\t'}; path=${rest#*$'\t'}
      if [[ -n $q ]]; then [[ ${path,,} == *"${q,,}"* ]] || continue; fi
      nn=${path##*/}; nn=${nn,,}; nn=${nn//[^[:alnum:]]/}
      if [[ -n $nb ]] && { [[ $nn == "$nb"* ]] || { (( ${#nb} >= 6 )) && [[ $nn == *"$nb"* ]]; }; }; then top+=("$line"); else others+=("$line"); fi
    done
    view=("${top[@]}" "${others[@]}")
    tot=${#view[@]}
    (( page * per >= tot )) && page=0
    first=$(( page * per )); last=$(( first + per )); (( last > tot )) && last=$tot
    clear_screen
    printf '%sPick a subtitle (.srt)%s' "$C_B" "$C_0"
    [[ -n $vid ]] && printf '   for: %s' "$(trunc "${vid##*/}")"
    printf '\n %d found%s' "$tot" "${q:+ for \"$q\"}"
    (( ${#top[@]} )) && [[ -z $q ]] && printf '   (* = named like the video)'
    printf '\n\n'
    (( tot == 0 )) && printf '  Nothing found. Try another word, r = scan again, p = type a path.\n'
    for (( i = first; i < last; i++ )); do
      line=${view[i]}; mt=${line%%$'\t'*}; rest=${line#*$'\t'}; size=${rest%%$'\t'*}; path=${rest#*$'\t'}
      fv_age "$mt"
      dir=${path%/*}; lbl=${dir##*/}; dir=${dir%/*}
      case ${dir##*/} in shared|0|emulated|storage|sdcard|"") ;; *) lbl="${dir##*/}/$lbl";; esac
      mark=" "; (( i < ${#top[@]} )) && [[ -z $q ]] && mark="*"
      printf ' %s%2d) %8s  %s  %s\n' "$mark" $(( i + 1 )) "$(human "$size")" "$AGE_TXT" "$(trunc "$lbl")"
      printf '        %s\n' "$(trunc "${path##*/}")"
    done
    (( tot > last )) && printf '\n  %s...%d more: type m%s\n' "$C_D" $(( tot - last )) "$C_0"
    printf '\n number = pick     word = search     m = more\n r = scan again   p = type a path   b = cancel\n'
    read -r -p "> " ans || return 1
    case ${ans,,} in
      b|"") return 1;;
      m) page=$(( page + 1 ));;
      r) fs_scan; q=""; page=0;;
      p) ans=$(ask "Path to the .srt" "")
         ans=${ans#[\'\"]}; ans=${ans%[\'\"]}; ans=${ans/#\~/$HOME}
         if [[ -f $ans ]]; then PICK_RESULT=$(readlink -f -- "$ans"); return 0; fi
         [[ -n $ans ]] && { warn "Not found: $ans"; sleep 1; };;
      /*) q=${ans#/}; page=0;;
      *)
        if [[ $ans =~ ^[0-9]+$ ]]; then
          if (( ans >= 1 && ans <= tot )); then
            line=${view[ans-1]}; PICK_RESULT=${line#*$'\t'*$'\t'}; return 0
          fi
        else q=$ans; page=0; fi;;
    esac
  done
}
resolve_srt() {   # SUB_FILE > a .srt next to the video > the finder over the whole phone  -> SRT_OUT ; rc 1 = cancelled
  SRT_OUT=""
  local p
  if [[ -n $SUB_FILE && -f $SUB_FILE ]]; then SRT_OUT=$SUB_FILE; return 0; fi
  [[ -n $SUB_FILE ]] && warn "Subtitle file not found: $SUB_FILE - looking for another one."
  if p=$(find_srt "$1" ask); then SRT_OUT=$p; return 0; fi
  if is_tty; then
    info "No .srt next to the video - pick one from your phone (or search by name):"; sleep 1
    find_subs "$1" && { SRT_OUT=$PICK_RESULT; return 0; }
    return 1
  fi
  warn "No .srt found next to the video."
  p=$(ask "Path to .srt (blank = cancel)" "")
  [[ -n $p && -f $p ]] && { SRT_OUT=$p; return 0; }
  return 1
}
set_subfile() {
  local p
  echo " Current: ${SUB_FILE:-auto-find (same name as the video)}"
  echo " Enter = auto-find   f = find / pick a file from the phone   or type a path"
  p=$(ask "Subtitle file" "")
  case $p in
    f|F) find_subs "" && SUB_FILE=$PICK_RESULT;;
    "")  SUB_FILE="";;
    *)   SUB_FILE=${p/#\~/$HOME};;
  esac
}
make_sub_filter() {   # $1 size  $2 color -> subtitles filter (needs ./sub.srt in cwd)
  local f="subtitles=sub.srt" fd
  fd=$(fonts_dir)
  [[ -n $fd ]] && f+=":fontsdir=$fd"
  f+=":force_style='FontSize=$1,PrimaryColour=$2,Outline=1,Shadow=1'"
  printf '%s' "$f"
}
lang3() {   # 2-letter -> 3-letter ISO 639 code (MP4 mov_text only stores 3-letter)
  case ${1,,} in
    fa) echo fas;; en) echo eng;; ar) echo ara;; de) echo ger;; es) echo spa;;
    fr) echo fra;; it) echo ita;; pt) echo por;; ru) echo rus;; tr) echo tur;;
    hi) echo hin;; ur) echo urd;; zh) echo zho;; ja) echo jpn;; ko) echo kor;;
    id) echo ind;; ms) echo msa;; nl) echo dut;; sv) echo swe;; no) echo nor;;
    da) echo dan;; fi) echo fin;; pl) echo pol;; az) echo aze;; ku) echo kur;;
    ps) echo pus;; tg) echo tgk;; he) echo heb;; sw) echo swa;; bn) echo ben;;
    ta) echo tam;; te) echo tel;; th) echo tha;; vi) echo vie;; el) echo gre;;
    uk) echo ukr;; ro) echo rum;; hu) echo hun;; sr) echo srp;; bg) echo bul;;
    hr) echo hrv;; sq) echo alb;; mk) echo mkd;; lt) echo lit;; lv) echo lav;;
    et) echo est;; sk) echo slk;; sl) echo slv;; ka) echo kat;; hy) echo hye;;
    am) echo amh;; ne) echo nep;; si) echo sin;; my) echo mya;; km) echo khm;;
    lo) echo lao;; ml) echo mal;; kn) echo kan;; mr) echo mar;; gu) echo guj;;
    pa) echo pan;; uz) echo uzb;; kk) echo kaz;; ky) echo kir;; tk) echo tuk;;
    *) printf '%s' "$1";;
  esac
}
setup_burn() {   # $1 src ; sets SUBFILTER (needs TMPD) ; 0 = burning subtitles
  SUBFILTER=""
  [[ $SUB_MODE == burn ]] || return 1
  local srt=""
  if [[ -n $SUB_FILE && -f $SUB_FILE ]]; then srt=$SUB_FILE
  else srt=$(find_srt "$1" 2>/dev/null) || srt=""; fi
  if [[ -z $srt ]]; then warn "No matching .srt found - subtitles skipped."; return 1; fi
  sub_stage_text "$srt" "$TMPD/sub.srt" "$SUB_LANG" || return 1
  if awk -v s="${TRIM_START:-0}" 'BEGIN{ exit !(s+0 > 0) }'; then
    shift_srt "$TMPD/sub.srt" "$TMPD/sub2.srt" "${TRIM_START:-0}" && mv -f "$TMPD/sub2.srt" "$TMPD/sub.srt" \
      && info "Subtitles re-timed to match the trim start."
  fi
  SUBFILTER=$(make_sub_filter "$SUB_SIZE" "$SUB_COLOR")
  info "Burning subtitles: $(basename -- "$srt")"
  return 0
}
shift_srt() {   # $1 in.srt  $2 out.srt  $3 seconds-to-subtract (drops cues that end before 0)
  awk -v sh="$3" '
    function ms(t,  a, b) { split(t, a, ","); split(a[1], b, ":"); return (((b[1]*60+b[2])*60+b[3])*1000) + (a[2]+0) }
    function fmt(v,  h, m, s, x) { if (v < 0) v = 0; h = int(v/3600000); m = int((v%3600000)/60000); s = int((v%60000)/1000); x = v%1000; return sprintf("%02d:%02d:%02d,%03d", h, m, s, x) }
    /^$/ { if (hold) { if (!drop) printf "%s", out; hold = 0; out = ""; drop = 0 } print ""; next }
    /^[0-9]+$/ { hold = 1; out = $0 "\n"; next }
    / --> / {
      if (!hold) { hold = 1; out = "" }
      split($0, p, " --> ")
      e = ms(p[2]) - sh*1000
      if (e <= 0) { drop = 1; next }
      out = out fmt(ms(p[1]) - sh*1000) " --> " fmt(e) "\n"; next
    }
    { if (hold) out = out $0 "\n"; else print }
    END { if (hold && !drop) printf "%s", out }
  ' "$1" > "$2" || { rm -f -- "$2"; return 1; }
  return 0
}

calc_edur() {   # sets EDUR + IN_OPTS from DUR and trim settings
  IN_OPTS=()
  EDUR=$(awk -v d="$DUR" -v s="${TRIM_START:-0}" -v e="${TRIM_END:-0}" \
    'BEGIN{ if (e>0 && e<d) d=e; d-=s; if (d<0) d=0; printf "%.3f", d }')
  awk -v d="$EDUR" 'BEGIN{ exit !(d>=0.2) }' || return 1
  if [[ -n $TRIM_START || -n $TRIM_END ]]; then IN_OPTS=(-ss "${TRIM_START:-0}" -t "$EDUR"); fi
  return 0
}

calc_bitrate() {   # video kbps needed to hit TARGET_MB (decimal MB, 3% safety margin)
  local a=0
  audio_plan
  case $AUDIO in
    aac)  if (( AUD_COPY )); then a=$SRC_ABR; else a=$ABR; fi;;
    copy) a=${SRC_ABR:-128};;
    none) a=0;;
  esac
  awk -v mb="$TARGET_MB" -v d="$EDUR" -v a="$a" \
    'BEGIN{ v = mb*8000*0.97/d - a; if (v < 40) exit 1; printf "%d", v }'
}
audio_plan() {   # AUD_COPY=1 when the source audio is already the target codec at/below the target bitrate
  AUD_COPY=0
  [[ $AUDIO == aac ]] || return 0
  case $AENC_NAME in
    libopus)    [[ $SRC_ACODEC == opus ]] || return 0;;
    libmp3lame) [[ $SRC_ACODEC == mp3 ]]  || return 0;;
    *)          [[ $SRC_ACODEC == aac ]]  || return 0;;
  esac
  [[ $SRC_ABR =~ ^[0-9]+$ ]] && (( SRC_ABR > 0 && SRC_ABR <= ABR )) || return 0
  if (( ABR <= 48 )); then (( SRC_ACH == 1 )) || return 0
  else (( SRC_ACH >= 1 && SRC_ACH <= 2 )) || return 0; fi
  AUD_COPY=1
}

# ============================ repair diagnostics (v2.1) ======================
# Deep checks for the classic "plays fine in VLC, drifts on the TV" problems:
# variable frame rate (VFR), odd audio sample rates, A/V start offsets,
# TV-unsafe codecs and missing faststart.

num_or0() { [[ $1 =~ ^-?[0-9]+(\.[0-9]+)?$ ]] && printf '%s' "$1" || echo 0; }

frac2dec() {   # "30000/1001" | "29.97" -> decimal number
  awk -v r="$1" 'BEGIN{
    n = split(r, a, "/")
    if (n == 2 && a[2] + 0 != 0) printf "%.4f", a[1] / a[2]
    else if (r ~ /^[0-9]*\.?[0-9]+$/) printf "%.4f", r + 0
    else print "0" }'
}

_diag_probe_run() {   # $1 file  $2 extra ffprobe flags (split on purpose)
  local f=$1 extra=$2 line kv k v ctype codec w h pix rfr afr st tb sr ch dur fmt ctime trc fo
  local vdone=0 adone=0
  local -a P
  D_VCODEC=""; D_W=0; D_H=0; D_PIX=""; D_RFPS=""; D_AFPS=""; D_VSTART=""; D_VTB=""
  D_ACODEC=""; D_ARATE=0; D_ACH=0; D_ASTART=""; D_ANUM=0; D_DUR=0; D_FMT=""; D_VTS=0
  D_CTIME=""; D_TRC=""; D_NSUBS=0; D_VDUR=""; D_ADUR=""; D_FIELD=""
  while IFS= read -r line; do
    ctype=""; codec=""; w=""; h=""; pix=""; rfr=""; afr=""; st=""; tb=""; sr=""; ch=""; dur=""; fmt=""; ctime=""; trc=""; fo=""
    IFS='|' read -ra P <<<"$line"
    for kv in "${P[@]:1}"; do
      k=${kv%%=*}; v=${kv#*=}
      case $k in
        codec_type)         ctype=$v;;
        codec_name)         codec=$v;;
        width)              w=$v;;
        height)             h=$v;;
        pix_fmt)            pix=$v;;
        r_frame_rate)       rfr=$v;;
        avg_frame_rate)     afr=$v;;
        start_time)         st=$v;;
        time_base)          tb=$v;;
        sample_rate)        sr=$v;;
        channels)           ch=$v;;
        duration)           dur=$v;;
        format_name)        fmt=$v;;
        color_transfer)     trc=$v;;
        field_order)        fo=$v;;
        tag:creation_time)  ctime=$v;;
      esac
    done
    case ${P[0]} in
      format) D_DUR=$dur; D_FMT=$fmt; D_CTIME=$ctime;;
      stream)
        case $ctype in
          video)
            if (( ! vdone )); then
              vdone=1; D_VCODEC=$codec; D_W=$w; D_H=$h; D_PIX=$pix; D_RFPS=$rfr; D_AFPS=$afr; D_VSTART=$st; D_VTB=$tb
              D_TRC=$trc; D_VDUR=$dur; D_FIELD=$fo
            fi;;
          audio)
            D_ANUM=$(( D_ANUM + 1 ))
            if (( ! adone )); then
              adone=1; D_ACODEC=$codec; D_ARATE=$sr; D_ACH=$ch; D_ASTART=$st; D_ADUR=$dur
            fi;;
          subtitle) D_NSUBS=$(( D_NSUBS + 1 ));;
        esac;;
    esac
  done < <(ffprobe -v error $extra -show_entries \
    'format=duration,format_name:format_tags=creation_time:stream=codec_type,codec_name,width,height,pix_fmt,r_frame_rate,avg_frame_rate,start_time,time_base,sample_rate,channels,color_transfer,duration,field_order' \
    -of compact -- "$f" 2>/dev/null)
}
diag_probe() {   # $1 file -> D_* fields; fails when there is no video stream (damaged headers get a bigger probe)
  local f=$1
  [[ -f $f ]] || return 1
  _diag_probe_run "$f" ""
  [[ -n $D_VCODEC ]] || _diag_probe_run "$f" "-analyzeduration 200M -probesize 200M"
  [[ -n $D_VCODEC ]] || return 1
  case $D_VCODEC in mjpeg|jpegls|png|bmp|tiff) return 1;; esac
  [[ $D_W =~ ^[0-9]+$ ]] || D_W=0
  [[ $D_H =~ ^[0-9]+$ ]] || D_H=0
  [[ $D_ARATE =~ ^[0-9]+$ ]] || D_ARATE=0
  [[ $D_ACH =~ ^[0-9]+$ ]] || D_ACH=0
  [[ $D_VDUR =~ ^[0-9]+(\.[0-9]+)?$ ]] || D_VDUR=""
  [[ $D_ADUR =~ ^[0-9]+(\.[0-9]+)?$ ]] || D_ADUR=""
  if [[ $D_VTB == */* && ${D_VTB#*/} =~ ^[0-9]+$ ]]; then D_VTS=${D_VTB#*/}; fi
  [[ $D_DUR =~ ^[0-9]+(\.[0-9]+)?$ ]] || D_DUR=0
  D_FMT=${D_FMT%%,*}; D_FMT=${D_FMT//\"/}
  return 0
}

diag_vfr_scan() { spin_start "frame timing"; diag_vfr_scan_run "$@"; local rc=$?; spin_stop; return $rc; }
diag_vfr_scan_run() {   # $1 file -> D_VFR D_FPSMED D_VFRBAD D_VFRDUP D_VFRN D_ROUND D_TSX
  # Samples three sections of the file (start / middle / near the end) so
  # timing problems hiding deep inside a movie are found too. Finds:
  #   D_VFR=1   variable frame rate (frames at genuinely uneven intervals)
  #   D_ROUND=1 constant rate but timestamps snapped to coarse ticks (e.g.
  #             whole milliseconds) - the classic GRADUAL-drift-on-TV cause
  #   D_TSX     1 = every sampled frame duration identical (exact timing),
  #             0 = not uniform, -1 = unknown (container has no durations)
  local f=$1 out iv all=""
  D_VFR=0; D_FPSMED=0; D_VFRBAD=0; D_VFRDUP=0; D_VFRN=0; D_ROUND=0; D_TSX=-1
  local -a ivs=("%+#300")
  if (( $(awk -v d="${D_DUR:-0}" 'BEGIN{print (d+0 > 25) ? 1 : 0}') )); then
    ivs+=("$(awk -v d="${D_DUR:-0}" 'BEGIN{printf "%.0f%%+#300", d/2}')" \
          "$(awk -v d="${D_DUR:-0}" 'BEGIN{printf "%.0f%%+#300", d*0.9}')")
  fi
  # the sections are independent, so they are scanned at the same time
  local td j=0 pid; local -a pids=()
  td=$(mktemp -d) || td=""
  if [[ -n $td ]]; then
    for iv in "${ivs[@]}"; do
      ffprobe -v error -select_streams v:0 -read_intervals "$iv" \
        -show_entries packet=pts_time,duration -of csv=p=0 -- "$f" >"$td/$j" 2>/dev/null &
      pids+=($!); j=$(( j + 1 ))
    done
    for pid in "${pids[@]}"; do wait_pid "$pid"; done
    for (( iv = 0; iv < j; iv++ )); do all+=$'\n'$(<"$td/$iv"); done
    rm -rf -- "$td"
  fi
  out=$(printf '%s' "$all" | awk -F, '
    BEGIN { vfr=0; fps=0; bad=0; dup=0; n1=0; rnd=0; tsx=-1 }
    $1 ~ /^[0-9]+(\.[0-9]+)?$/ { p[np++] = $1 + 0 }
    $2 ~ /^[0-9]+$/ && $2 + 0 > 0 { d[nd++] = $2 + 0 }
    END {
      if (np >= 12) {
        m = np - 1
        for (i = 0; i < m; i++) for (j = i + 1; j < np; j++) if (p[j] < p[i]) { t = p[i]; p[i] = p[j]; p[j] = t }
        for (i = 0; i < m; i++) { dd[i] = p[i+1] - p[i]; s[i] = dd[i] }
        for (i = 0; i < m; i++) for (j = i + 1; j < m; j++) if (s[j] < s[i]) { t = s[i]; s[i] = s[j]; s[j] = t }
        med = s[int(m/2)]
        if (med > 0) {
          bad = 0; dup = 0
          for (i = 0; i < m; i++) {
            r = dd[i] / med
            if (r < 0.25) dup++
            else if (r < 0.98 || r > 1.02) bad++
          }
          vfr = ((bad > m/50) || dup > 0) ? 1 : 0
          fps = 1/med; n1 = np
        }
      }
      if (nd >= 10) {
        for (i = 0; i < nd; i++) for (j = i + 1; j < nd; j++) if (d[j] < d[i]) { t = d[i]; d[i] = d[j]; d[j] = t }
        dmed = d[int(nd/2)]
        if (dmed > 0) {
          u = 0; prev = -1
          for (i = 0; i < nd; i++) if (d[i] != prev) { u++; prev = d[i] }
          tsx = (u == 1) ? 1 : 0
          # constant rate but only 2-3 nearly-equal tick values -> rounded
          if (tsx == 0 && u <= 3 && (d[nd-1] - d[0]) / dmed < 0.06) rnd = 1
        }
      }
      printf "%d %.6f %d %d %d %d %d\n", vfr, fps, bad, dup, n1, rnd, tsx
    }')
  [[ -n $out ]] && read -r D_VFR D_FPSMED D_VFRBAD D_VFRDUP D_VFRN D_ROUND D_TSX <<<"$out"
  return 0
}

diag_faststart() {   # $1 file -> D_FAST: 1 = faststart, 0 = moov at end, -1 = n/a
  D_FAST=-1
  local f=$1 line off name mo="" mdat=""
  case ${f##*.} in
    mp4|MP4|m4v|M4V|mov|MOV|3gp|3GP|3g2|3G2) ;;
    *) return 0;;
  esac
  # 'moov' before 'mdat' = faststart. One pass over the first 2 MB finds both
  # atoms in file order (small files: the ORDER matters, not just presence).
  while IFS=: read -r off name; do
    case $name in
      moov) [[ -n $mo ]]   || mo=$off;;
      mdat) [[ -n $mdat ]] || mdat=$off;;
    esac
    [[ -n $mo && -n $mdat ]] && break
  done < <(LC_ALL=C head -c 2097152 -- "$f" 2>/dev/null | LC_ALL=C grep -abo -e moov -e mdat 2>/dev/null)
  if [[ -n $mo ]]; then
    if [[ -z $mdat ]] || (( mo < mdat )); then D_FAST=1; else D_FAST=0; fi
  else
    D_FAST=0
  fi
}

snap_fps() {   # $1 detected fps -> "<fps-filter arg> <display>" (NTSC as exact fractions)
  awk -v f="$1" 'BEGIN{
    split("23.976 24 25 29.97 30 48 50 59.94 60 15", vals, " ")
    split("24000/1001 24 25 30000/1001 30 48 50 60000/1001 60 15", args, " ")
    best = 1; bd = f - vals[1]; if (bd < 0) bd = -bd
    for (i = 2; i <= 10; i++) { d = f - vals[i]; if (d < 0) d = -d; if (d < bd) { bd = d; best = i } }
    if (bd / vals[best] <= 0.03) printf "%s %.3f", args[best], vals[best]
    else printf "%.3f %.3f", f, f }'
}

diag_report() {   # $1 file -> human-readable sync / TV-compatibility report
  local f=$1 vst ast aoff ms offword i=0
  local -a probs=()
  DIAG_NPROBS=-1; DIAG_PROBS=()
  diag_probe "$f" || { err "No video stream (damaged or not a video): $(basename -- "$f")"; return 1; }
  diag_vfr_scan "$f"; diag_faststart "$f"
  vst=$(num_or0 "$D_VSTART"); ast=$(num_or0 "$D_ASTART")
  printf '\n%s== Diagnosis: %s ==%s\n' "$C_B" "$(basename -- "$f")" "$C_0"
  printf '  File       : %s, %s, %s\n' "${D_FMT:-?}" "$(fmt_time "$D_DUR")" "$(human "$(fsize "$f")")"
  printf '  Video      : %sx%s %s %s, %s fps, 1/%s time base\n' "$D_W" "$D_H" "$D_VCODEC" "$D_PIX" "$(frac2dec "$D_RFPS")" "$( (( D_VTS > 0 )) && echo "$D_VTS" || echo "?" )"
  if (( D_ROUND )); then
    probs+=("rounded video timestamps - the No.1 cause of GRADUAL audio drift on TVs")
    printf '  Timing     : %srounded timestamps%s (frame times snapped to coarse 1/%s ticks)\n' \
      "$C_Y" "$C_0" "$( (( D_VTS > 0 )) && echo "$D_VTS" || echo "?" )"
  elif (( D_VFR )); then
    probs+=("variable frame rate (VFR) - causes stutter and drift on TVs")
    printf '  Timing     : %svariable frame rate%s (%d of %d frames uneven, %d dup, median %.2f fps)\n' \
      "$C_Y" "$C_0" "$D_VFRBAD" "$D_VFRN" "$D_VFRDUP" "$D_FPSMED"
  else
    printf '  Timing     : constant frame rate, exact timestamps%s (ok)%s\n' "$C_D" "$C_0"
  fi
  if (( D_ANUM > 0 )); then
    printf '  Audio      : %s %s Hz, %s ch, starts at %s s\n' "${D_ACODEC:-?}" "$D_ARATE" "$D_ACH" "$ast"
    case $D_ACODEC in aac|ac3|eac3) ;; *) probs+=("audio codec '$D_ACODEC' - not reliably playable on TV/USB players");; esac
    [[ $D_ARATE == 48000 ]] || probs+=("audio sample rate ${D_ARATE} Hz - non-48k audio drifts on some players")
  else
    printf '  Audio      : (none)\n'
  fi
  aoff=$(awk -v a="$ast" -v v="$vst" 'BEGIN{ printf "%.3f", a - v }')
  if awk -v x="$aoff" 'BEGIN{ x = (x < 0) ? -x : x; exit !(x > 0.04) }'; then
    ms=$(awk -v x="$aoff" 'BEGIN{ printf "%d", x * 1000 }')
    offword=$(awk -v x="$aoff" 'BEGIN{ print (x > 0) ? "late" : "early" }')
    probs+=("audio starts ${ms#-} ms $offword relative to the video (constant offset)")
    printf '  A/V start  : video %s s, audio %s s -> %saudio starts %s ms %s%s\n' \
      "$vst" "$ast" "$C_Y" "${ms#-}" "$offword" "$C_0"
  else
    printf '  A/V start  : aligned (video %s s, audio %s s)\n' "$vst" "$ast"
  fi
  [[ $D_VCODEC != h264 ]] && probs+=("video codec '$D_VCODEC' - old TVs want H.264")
  [[ $D_PIX != yuv420p ]] && probs+=("pixel format '$D_PIX' - old TVs want 8-bit yuv420p")
  case $D_FAST in
    1)  printf '  MP4 index  : faststart (ok)\n';;
    0)  probs+=("MP4 index (moov) at the end - slow or broken start on TV/USB players")
        printf '  MP4 index  : %smoov at the end (no faststart)%s\n' "$C_Y" "$C_0";;
    *)  printf '  MP4 index  : (not an MP4-family file)\n';;
  esac
  if (( ${#probs[@]} )); then
    printf '\n  %s! Problems found (%d):%s\n' "$C_Y" "${#probs[@]}" "$C_0"
    for p in "${probs[@]}"; do i=$(( i + 1 )); printf '    %d. %s\n' "$i" "$p"; done
    printf '\n  %s-> Fix them with:  vc --repair %s%s\n' "$C_G" "$(basename -- "$f")" "$C_0"
  else
    printf '\n  %sNo sync problems found - should play fine on any device.%s\n' "$C_G" "$C_0"
  fi
  DIAG_NPROBS=${#probs[@]}; DIAG_PROBS=("${probs[@]}")
  return 0
}

# ----------------------------------------------------- ffmpeg arg builders ---
build_vf() {
  local f=() sf=""
  [[ $SCALER == lanczos ]] && sf=":flags=lanczos"
  # interlaced sources (DVD, TV recordings): remove the comb lines first
  case $SRC_FIELD in tt|bb|tb|bt) (( DEINT )) && f+=("yadif=mode=0:parity=-1:deint=1");; esac
  [[ -n $LOGO_GRAPH ]] && f+=("$LOGO_GRAPH")       # logo removal works on the untouched source picture
  [[ -n $FS_GRAPH ]] && f+=("$FS_GRAPH")           # the frame stabilizer too (it must see every source picture, so it comes before fps / scale)
  [[ -n $ENH_VF ]] && f+=("$ENH_VF")               # the enhancer: clean-up, enlarging, detail, tone (its own scale; HEIGHT is 0 in this mode)
  [[ -n $CROP_VF ]] && f+=("$CROP_VF")
  # frame-rate limit FIRST: dropped frames are never scaled or denoised
  if (( FPS > 0 )) && awk -v s="$SRC_FPS" -v t="$FPS" 'BEGIN{ exit !(s > t+0.5) }'; then
    f+=("fps=$FPS")
  fi
  if (( HEIGHT > 0 )); then
    f+=("scale='if(gt(iw,ih),-2,min($HEIGHT,iw))':'if(gt(iw,ih),min($HEIGHT,ih),-2)'$sf")
  fi
  (( FS_ALPHA )) || case $DENOISE in      # (hqdn3d would drop the transparency)
    1) f+=("hqdn3d=1.5:1.5:6:6");;
    2) f+=("hqdn3d=3:2.5:8:7");;
    3) f+=("hqdn3d=4:3:10:8");;
  esac
  (IFS=,; printf '%s' "${f[*]}")
}
build_venc() {   # $1 = single|p1|p2   $2 = video kbps (empty = CRF mode)
  local pass=$1 br=$2 xp="log-level=error" th=""
  VENC=()
  (( THREADS_PER_JOB > 0 )) && th=$THREADS_PER_JOB
  case $CODEC in
    x265)
      VENC+=(-c:v libx265 -preset "$SPEED" -pix_fmt yuv420p)
      (( CT_HVC )) && VENC+=(-tag:v hvc1)
      if [[ -n $br ]]; then VENC+=(-b:v "${br}k"); else VENC+=(-crf "$CRF"); fi
      case $pass in
        p1) xp+=":pass=1:stats=$TMPD/x265.stats";;
        p2) xp+=":pass=2:stats=$TMPD/x265.stats";;
      esac
      [[ -n $th ]] && xp+=":pools=$th"
      VENC+=(-x265-params "$xp");;
    x264)
      VENC+=(-c:v libx264 -preset "$SPEED" -pix_fmt yuv420p)
      [[ -n $th ]] && VENC+=(-threads "$th")
      [[ $OUT_EXT == avi ]] && VENC+=(-bf 0)
      if [[ -n $br ]]; then VENC+=(-b:v "${br}k"); else VENC+=(-crf "$CRF"); fi
      case $pass in
        p1) VENC+=(-pass 1 -passlogfile "$TMPD/x264");;
        p2) VENC+=(-pass 2 -passlogfile "$TMPD/x264");;
      esac;;
    av1)
      VENC+=(-c:v libsvtav1 -preset "$(svt_preset_num)" -pix_fmt yuv420p)
      [[ -n $th ]] && VENC+=(-threads "$th")
      if [[ -n $br ]]; then VENC+=(-b:v "${br}k"); else VENC+=(-crf "$CRF"); fi;;
    vp9)
      VENC+=(-c:v libvpx-vp9 -pix_fmt yuv420p -row-mt 1 -tile-columns 2 -deadline good -cpu-used "$(vp9_cpu)" -threads "${th:-$(nproc 2>/dev/null || echo 4)}")
      (( FS_ALPHA )) && VENC+=(-pix_fmt yuva420p -auto-alt-ref 0)       # transparent outside the frame (the later -pix_fmt wins)
      if [[ -n $br ]]; then VENC+=(-b:v "${br}k"); else VENC+=(-b:v 0 -crf "$CRF"); fi
      case $pass in
        p1) VENC+=(-pass 1 -passlogfile "$TMPD/vp9");;
        p2) VENC+=(-pass 2 -passlogfile "$TMPD/vp9");;
      esac;;
    hw265) VENC+=(-c:v hevc_mediacodec -b:v "${br:-$VBR}k")
           (( CT_HVC )) && VENC+=(-tag:v hvc1);;
    hw264) VENC+=(-c:v h264_mediacodec -b:v "${br:-$VBR}k");;
  esac
}
build_aenc() {
  audio_plan
  local ac=2; (( ABR <= 48 )) && ac=1
  case $AUDIO in
    none) AENC=(-an);;
    copy) if acodec_ok "$SRC_ACODEC"; then AENC=(-c:a copy)
          else
            case $AENC_NAME in libopus) AENC=(-c:a libopus -b:a "${ABR}k" -vbr on);; libmp3lame) AENC=(-c:a libmp3lame -b:a "${ABR}k");; *) AENC=(-c:a aac -b:a "${ABR}k");; esac
          fi;;
    *)    if (( AUD_COPY )); then
            AENC=(-c:a copy)
          else
            case $AENC_NAME in
              libopus)    AENC=(-c:a libopus -b:a "${ABR}k" -ac "$ac" -vbr on);;
              libmp3lame) AENC=(-c:a libmp3lame -b:a "${ABR}k" -ac "$ac");;
              *)          AENC=(-c:a aac -b:a "${ABR}k" -ac "$ac");;
            esac
          fi;;
  esac
}
acodec_ok() {   # can this source audio codec be copied into the chosen container? (empty = no audio = fine)
  [[ -n $1 ]] || return 0
  case $OUT_EXT in
    mkv)  return 0;;
    webm) [[ $1 == opus || $1 == vorbis ]];;
    avi)  case $1 in mp3|aac|ac3|pcm_s16le) return 0;; *) return 1;; esac;;
    ts)   case $1 in aac|ac3|eac3|mp2|mp3) return 0;; *) return 1;; esac;;
    *)    case $1 in aac|mp3|ac3|eac3|alac|opus) return 0;; *) return 1;; esac;;
  esac
}

# --------------------------------------------------- progress-bar runner -----
# run_ffmpeg LABEL PASS_INDEX PASS_TOTAL <ffmpeg args...>
run_ffmpeg() {   # run_ffmpeg LABEL PASS_INDEX PASS_TOTAL <ffmpeg args...>
  local label=$1 pi=$2 pt=$3 rc w edur_us
  shift 3
  mkdir -p "$CONF_DIR" 2>/dev/null
  detect_ff_caps
  if (( SIMPLE )); then
    if [[ -n ${PROG_FILE:-} ]]; then      # parallel batch: the parent shows one live line from these files
      secs_us "${EDUR:-0}"; printf '%s %s %s\n' "$SECS_US" "$pi" "$pt" > "$PROG_FILE.meta"; : > "$PROG_FILE"
      ffmpeg -nostdin -hide_banner -loglevel error -nostats -progress "$PROG_FILE" "${STATS_OPT[@]}" -y "$@" 2>>"${LOGF:-$LOG}"
      return $?
    fi
    ffmpeg -nostdin -hide_banner -loglevel error -y "$@" 2>>"${LOGF:-$LOG}"
    return $?
  fi
  [[ -n $TERM_COLS ]] || refresh_cols
  secs_us "${EDUR:-0}"; edur_us=$SECS_US; (( edur_us < 1 )) && edur_us=1
  local anim=0; [[ -t 1 ]] && anim=1
  ffmpeg -nostdin -hide_banner -loglevel error -progress pipe:1 -nostats "${STATS_OPT[@]}" -y "$@" 2>>"${LOGF:-$LOG}" |
  {
    # pure-bash progress; a short read timeout keeps the spinner moving while ffmpeg is quiet
    local cur=0 spd=0 key val pct=0 es sp="" f3 line buf="" st size=0 extra="starting" name=${label:-encoding}
    while :; do
      if (( anim )); then IFS= read -r -t 0.25 line; st=$?; else IFS= read -r line; st=$?; fi
      if (( st > 128 )); then buf+=$line; ui_line "$name" "$pct" "$extra"; continue; fi
      (( st != 0 )) && break
      line=$buf$line; buf=""; key=${line%%=*}; val=${line#*=}
      case $key in
        out_time_us|out_time_ms) [[ $val =~ ^[0-9]+$ ]] && cur=$val;;
        total_size) [[ $val =~ ^[0-9]+$ ]] && size=$val;;
        speed)
          val=${val//[x ]/}
          if [[ $val =~ ^([0-9]+)(\.([0-9]+))?$ ]]; then
            f3=${BASH_REMATCH[3]}000; spd=$(( 10#${BASH_REMATCH[1]} * 1000 + 10#${f3:0:3} )); sp="${val}x"
          else spd=0; sp=""; fi;;
        progress)
          (( cur > edur_us )) && cur=$edur_us
          pct=$(( ((pi - 1) * edur_us + cur) * 100 / (pt * edur_us) ))
          extra=""
          if (( spd > 0 )); then es=$(( ((pt - pi) * edur_us + edur_us - cur) / (spd * 1000) )); ui_mmss "$es"; extra="left $UI_T"; fi
          (( pt > 1 )) && extra+="${extra:+ · }pass $pi/$pt"
          [[ -n $sp ]] && extra+="${extra:+ · }$sp"
          (( size > 1048576 )) && extra+="${extra:+ · }$(( size / 1048576 )) MB"
          (( anim )) && ui_line "$name" "$pct" "$extra";;
      esac
    done
  }
  rc=${PIPESTATUS[0]}
  (( anim )) && printf '\r\033[K'
  return "$rc"
}

# -------------------------------------------------------------- file naming ---
unique_file() {   # dir base ext -> unique path
  local dir=$1 base=$2 ext=$3 out n=0
  mkdir -p -- "$dir" 2>/dev/null
  out="$dir/$base.$ext"
  while [[ -e $out ]]; do n=$(( n + 1 )); out="$dir/${base}_$n.$ext"; done
  printf '%s' "$out"
}
unique_out() {
  local src=$1 dir base
  dir=${OUTDIR:-$(dirname -- "$src")}
  [[ $dir == /* ]] || dir="$PWD/$dir"      # the encoder runs inside a temp folder: a relative -o would point there
  base=$(basename -- "$src"); base=${base%.*}
  unique_file "$dir" "${base}${SUFFIX}" "$OUT_EXT"
}

CUR_CLAIM=""
claim_file() {   # $1 wanted path -> CLAIMED = a path this process now owns (atomic, so parallel jobs never share a name)
  local p=$1 stem ext n=0
  stem=${p%.*}; ext=${p##*.}; CLAIMED=$p; CUR_CLAIM=""
  mkdir -p -- "$(dirname -- "$p")" 2>/dev/null
  until ( set -C; : > "$CLAIMED" ) 2>/dev/null; do
    [[ -e $CLAIMED ]] || { CLAIMED=$p; return 1; }      # the folder is not writable: let commit_out report it
    n=$(( n + 1 )); CLAIMED="${stem}_$n.$ext"
  done
  CUR_CLAIM=$CLAIMED
}
wait_pid() {   # $1 pid -> its exit status; a trapped signal (screen rotation = SIGWINCH) must NOT end the wait early
  local p=$1 rc=0
  while :; do
    wait "$p" 2>/dev/null; rc=$?
    if (( rc > 128 )) && kill -0 "$p" 2>/dev/null; then continue; fi
    break
  done
  return $rc
}
add_result() {   # name in out saved time status src dst
  local line
  line=$(printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s' "$@")
  RESULTS+=("$line")
  [[ -n $RESULT_FILE ]] && printf '%s\n' "$line" >> "$RESULT_FILE" 2>/dev/null
  return 0
}
tally() {   # ok|fail|skip  in_sz  out_sz   (parallel-safe via STATS file)
  case $1 in
    ok)   N_OK=$(( N_OK + 1 )); TOTAL_IN=$(( TOTAL_IN + ${2:-0} )); TOTAL_OUT=$(( TOTAL_OUT + ${3:-0} ));;
    fail) N_FAIL=$(( N_FAIL + 1 ));;
  esac
  [[ -n $STATS ]] && printf '%s %s %s\n' "$1" "${2:-0}" "${3:-0}" >> "$STATS" 2>/dev/null
  return 0
}

# --------------------------------------------------------- output staging ---
# Android shared storage (/storage/emulated/0) is a FUSE mount: ffmpeg's
# +faststart trailer step re-opens the finished file to move the MP4 index
# to the front, and on that bridge it dies with "Unable to re-open ... output
# file for shifting data" after long encodes - hours of work lost at the very
# last second. So every MP4 is BUILT on fast local storage first and moved to
# the destination in one sequential pass: faststart always works, encoding
# writes stay on the fast filesystem, and no half-written files (or .part
# leftovers that download managers love to grab) ever appear in your folders.
stage_root() {   # pick a local-fast build directory (once per run)
  [[ -n $STAGE_ROOT && -d $STAGE_ROOT ]] && return 0
  local -a try=()
  [[ -n $TMPDIR && -d $TMPDIR ]] && try+=("$TMPDIR")
  [[ -n $PREFIX && -d $PREFIX/tmp ]] && try+=("$PREFIX/tmp")
  [[ -d /data/data/com.termux/files/usr/tmp ]] && try+=("/data/data/com.termux/files/usr/tmp")
  [[ -d /tmp && -w /tmp ]] && try+=("/tmp")
  try+=("$HOME/.vc-tmp")
  local d
  STAGE_ROOT=""
  for d in "${try[@]}"; do
    [[ -d $d && -w $d ]] || continue
    STAGE_ROOT=$(mktemp -d "$d/vc.XXXXXX" 2>/dev/null) && return 0
  done
  return 1
}
stage_free() {   # bytes free on the staging filesystem (0 = unknown)
  [[ -n $STAGE_ROOT ]] || { echo 0; return; }
  df -Pk "$STAGE_ROOT" 2>/dev/null | awk 'NR==2{printf "%d", $4*1024}'
}
out_tmp() {   # $1 final path, $2 approx bytes needed -> sets OT_TMP, OT_DIRECT
  OT_TMP=""; OT_DIRECT=0
  local fin=$1 need=${2:-0} free
  [[ $fin == /* ]] || fin="$PWD/$fin"
  if [[ -z $VC_NOSTAGE ]] && stage_root; then
    free=$(stage_free)
    if (( need <= 0 )) || (( free > need + 52428800 )) || (( free > 268435456 )); then
      OT_TMP=$(mktemp "${STAGE_ROOT%/}/$(basename -- "$fin").XXXXXX" 2>/dev/null) && return 0
    fi
  fi
  # last resort: build right next to the destination, without faststart
  OT_DIRECT=1; OT_TMP="$fin.$BASHPID.vcpart"
  if (( STAGE_WARNED++ == 0 )); then
    warn "No local staging space - writing next to the destination without faststart."
    warn "Free some space inside Termux (\$HOME) to switch the safe fast path on."
  fi
}
commit_out() {   # $1 built tmp, $2 final path: a failed move never leaves an empty placeholder behind
  _commit_out "$1" "$2" && return 0
  [[ -f $2 && ! -s $2 ]] && rm -f -- "$2"
  return 1
}
_commit_out() {   # $1 built tmp, $2 final path -> 0 = the file is in place
  local src=$1 dst=$2 sz dev1 dev2 copid p rc
  [[ -s $src ]] || return 1
  sz=$(fsize "$src")
  mkdir -p -- "$(dirname -- "$dst")" 2>/dev/null
  dev1=$(stat -c %d -- "$src" 2>/dev/null) || dev1=??
  dev2=$(stat -c %d -- "$(dirname -- "$dst")" 2>/dev/null) || dev2=??
  if [[ $dev1 == "$dev2" ]] || (( sz < 52428800 )); then
    if mv -f -- "$src" "$dst" 2>/dev/null && [[ -s $dst ]]; then return 0; fi
    rm -f -- "$dst" 2>/dev/null
  fi
  # big file onto a different filesystem (e.g. Termux -> /storage/emulated):
  # copy with a progress display, then drop the staged original
  if (( SIMPLE )); then
    if cp -f -- "$src" "$dst" && rm -f -- "$src" && [[ -s $dst ]]; then return 0; fi
    rm -f -- "$dst" 2>/dev/null; return 1
  fi
  printf '\n'
  info "Moving $(human "$sz") to $(pretty "$(dirname -- "$dst")") ..."
  cp -f -- "$src" "$dst.vcmove" & copid=$!
  while kill -0 "$copid" 2>/dev/null; do
    p=$(fsize "$dst.vcmove"); (( sz > 0 )) && p=$(( p * 100 / sz )) || p=0
    (( p > 100 )) && p=100
    [[ -t 1 ]] && ui_line "saving" "$p" "$(( p * sz / 100 / 1048576 )) of $(( sz / 1048576 )) MB"
    sleep 0.25
  done
  wait_pid "$copid"; rc=$?
  printf '\r\033[K'
  if (( rc != 0 )) || ! mv -f -- "$dst.vcmove" "$dst" 2>/dev/null; then
    rm -f -- "$dst.vcmove" 2>/dev/null; return 1
  fi
  rm -f -- "$src"
  [[ -s $dst ]] && return 0
  return 1
}

# ------------------------------------------------------- compress one file ---

container_rules() {   # sets CT_* for OUT_EXT and nudges CODEC/OUT_EXT when they cannot go together (call inside compress_file: CODEC/OUT_EXT are local there)
  AENC_NAME=aac; CT_SUBS=mov_text; CT_FMT=mp4; CT_FAST=1; CT_STAGE=1; CT_HVC=1
  if [[ $CODEC == vp9 ]] && [[ $OUT_EXT == mp4 || $OUT_EXT == mov || $OUT_EXT == avi || $OUT_EXT == ts ]]; then
    [[ $PRESET_NAME == web ]] || warn "VP9 belongs in WebM (or MKV) - writing WebM for this file."; OUT_EXT=webm
  fi
  case $OUT_EXT in
    mp4) ;;
    mov) CT_FMT=mov;;
    mkv) CT_FMT=matroska; CT_SUBS=srt; CT_FAST=0; CT_STAGE=0; CT_HVC=0;;
    webm)
      CT_FMT=webm; CT_SUBS=webvtt; CT_FAST=0; CT_STAGE=0; CT_HVC=0; AENC_NAME=libopus
      case $CODEC in
        vp9|av1) ;;
        x265) warn "WebM holds VP9/AV1 only - using VP9 for this file."; CODEC=vp9; CRF=$(( CRF + 7 )); SPEED=${SPEED/ultrafast/veryfast};;
        x264) warn "WebM holds VP9/AV1 only - using VP9 for this file."; CODEC=vp9; CRF=$(( CRF + 8 ));;
        *)    warn "WebM holds VP9/AV1 only - using VP9 for this file."; CODEC=vp9; CRF=34;;
      esac
      (( CRF > 63 )) && CRF=63
      have_enc libopus || AENC_NAME=libvorbis;;
    avi)
      CT_FMT=avi; CT_SUBS=""; CT_FAST=0; CT_STAGE=0; CT_HVC=0
      have_enc libmp3lame && AENC_NAME=libmp3lame
      case $CODEC in
        x264) ;;
        x265|av1|hw265|hw264|vp9) warn "AVI works best with H.264 - using x264 for this file."
              case $CODEC in x265) CRF=$(( CRF > 5 ? CRF - 5 : 18 ));; vp9) CRF=$(( CRF > 12 ? CRF - 12 : 20 ));; av1) CRF=$(( CRF > 13 ? CRF - 13 : 20 ));; esac
              CODEC=x264;;
      esac;;
    ts)
      CT_FMT=mpegts; CT_SUBS=""; CT_FAST=0; CT_STAGE=0; CT_HVC=0
      case $CODEC in
        vp9|av1) warn "MPEG-TS needs H.264/H.265 - using x264 for this file."; CODEC=x264; CRF=$(( CRF > 13 ? CRF - 13 : 20 ));;
      esac;;
  esac
  return 0
}

autocrop_find() { spin_start "checking black bars"; autocrop_find_run "$@"; local rc=$?; spin_stop; return $rc; }
autocrop_find_run() {   # $1 src -> CROP_VF ("crop=W:H:X:Y" or ""): black bars measured at 3 points, applied only when they agree
  local src=$1 st pos t out crop fw="" fh="" n=0 ux0=99999 uy0=99999 ux1=0 uy1=0 i dx
  local -a CX=() CY=() CR=() CB=()
  local w h x y W H
  CROP_VF=""
  st=${TRIM_START:-0}
  for pos in 0.2 0.5 0.8; do
    t=$(awk -v s="$st" -v d="${EDUR:-$DUR}" -v p="$pos" 'BEGIN{ printf "%.2f", s + d * p }')
    out=$(ffmpeg -nostdin -hide_banner -v info -ss "$t" -t 2 -i "$src" -map 0:v:0 -an \
          -vf "cropdetect=24:2:0,showinfo" -f null - 2>&1)
    if [[ -z $fw && $out =~ \ s:([0-9]+)x([0-9]+) ]]; then fw=${BASH_REMATCH[1]}; fh=${BASH_REMATCH[2]}; fi
    crop=$(grep -o 'crop=[0-9]*:[0-9]*:[0-9]*:[0-9]*' <<<"$out" | tail -n1)
    [[ $crop =~ crop=([0-9]+):([0-9]+):([0-9]+):([0-9]+) ]] || return 1
    w=${BASH_REMATCH[1]}; h=${BASH_REMATCH[2]}; x=${BASH_REMATCH[3]}; y=${BASH_REMATCH[4]}
    CX+=("$x"); CY+=("$y"); CR+=("$(( x + w ))"); CB+=("$(( y + h ))")
    (( x < ux0 )) && ux0=$x; (( y < uy0 )) && uy0=$y
    (( x + w > ux1 )) && ux1=$(( x + w )); (( y + h > uy1 )) && uy1=$(( y + h ))
    n=$(( n + 1 ))
  done
  [[ -n $fw && $n -eq 3 ]] || return 1
  for (( i = 0; i < 3; i++ )); do          # all three scenes must agree within 8 px, or the bars are not reliable
    for dx in $(( CX[i] - ux0 )) $(( CY[i] - uy0 )) $(( ux1 - CR[i] )) $(( uy1 - CB[i] )); do
      if (( dx > 8 )); then info "  Black bars differ between scenes - not cropping."; return 1; fi
    done
  done
  ux0=$(( ux0 / 2 * 2 )); uy0=$(( uy0 / 2 * 2 ))
  W=$(( (ux1 - ux0) / 2 * 2 )); H=$(( (uy1 - uy0) / 2 * 2 ))
  (( W > 0 && H > 0 )) || return 1
  (( W * H * 100 <= fw * fh * 97 )) || return 1                 # less than 3% saved: not worth it
  (( W * H * 100 >= fw * fh * 55 )) || { info "  Crop would remove over 45% of the picture - ignored (dark scenes?)."; return 1; }
  CROP_VF="crop=$W:$H:$ux0:$uy0"
  info "  Black bars found: ${fw}x${fh} -> ${W}x${H}"
  return 0
}
compress_decode_ok() { spin_start "verifying output"; compress_decode_ok_run "$@"; local rc=$?; spin_stop; return $rc; }
compress_decode_ok_run() {   # $1 output -> 0 only if the WHOLE file decodes without a single error (used before deleting an original)
  local e rc
  e=$(mktemp) || return 1
  ffmpeg -nostdin -v error -i "$1" -map 0:v:0 -map '0:a?' -f null - 2>"$e"; rc=$?
  if (( rc == 0 )) && [[ ! -s $e ]]; then rm -f -- "$e"; return 0; fi
  rm -f -- "$e"; return 1
}
compress_file() {
  local CODEC=$CODEC CRF=$CRF SPEED=$SPEED OUT_EXT=$OUT_EXT      # container rules may adjust these for THIS file only
  local src=$1 fidx=${2:-0} fn=${3:-0} tag=""
  local name dst tmp in_sz out_sz saved passes=1 br="" vf rc=0 odur status t0=$SECONDS
  local extarg=() maps=() scodec=() submeta=() fmt fast subfilter="" srt="" keepsubs subn ex_nsubs ex_bad prev
  (( fidx > 0 )) && tag="[$fidx/$fn] "
  name=$(basename -- "$src")
  if ! probe "$src"; then
    add_result "$name" "-" "-" "-" "-" "FAILED (unreadable)" "$src" ""
    tally fail; return 1
  fi
  ex_nsubs=$SRC_NSUBS; ex_bad=$SRC_SUBBAD     # one probe call gave us everything
  (( LOGO_MODE )) && logo_pick_ext "$src"
  [[ -n $FS_MODE ]] && fs_pick_ext "$src"
  container_rules
  in_sz=$(fsize "$src")
  if ! calc_edur; then
    err "Trim range is outside the video."
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (trim)" "$src" ""
    tally fail; return 1
  fi
  printf '  %s%s%dx%d %s %s fps | %s | %s%s\n' "$tag" "$C_D" "$SRC_W" "$SRC_H" "$SRC_VCODEC" "$SRC_FPS" \
    "$(fmt_time "$EDUR")" "$(human "$in_sz")" "$C_0"
  case $SRC_TRC in
    smpte2084|arib-std-b67)
      [[ $CODEC == hw* ]] || warn "HDR video detected: 8-bit SDR output can look washed out. Keep the original if colours matter.";;
  esac

  if (( SKIP_DONE )) && prev=$(done_output "$src"); then
    ok "${tag}Already done - skipped: $(basename -- "$prev")"
    add_result "$name" "$(human "$in_sz")" "$(human "$(fsize "$prev")")" "-" "-" "SKIPPED (already done)" "$src" "$prev"
    return 0
  fi

  if (( TARGET_MB > 0 )); then
    if (( in_sz <= TARGET_MB * 1000000 )) && [[ -z $TRIM_START$TRIM_END ]]; then
      warn "Already under ${TARGET_MB} MB - skipped."
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "SKIPPED (under target)" "$src" ""
      return 0
    fi
    if ! br=$(calc_bitrate); then
      err "Target ${TARGET_MB} MB is too small for a video this long."
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (target too small)" "$src" ""
      tally fail; return 1
    fi
    echo "  Video bitrate: ${br} kbps"
  elif [[ $CODEC == hw* ]]; then
    br=$VBR
  fi
  [[ $CODEC == av1 ]] && passes=1
  [[ -n $br && $CODEC == x* ]] && passes=2
  audio_plan
  (( AUD_COPY )) && printf '  %sAudio: AAC %s kbps is already at/below the target - copied, no re-encode%s\n' "$C_D" "$SRC_ABR" "$C_0"

  if (( LOGO_MODE )); then          # find (or take) the logo areas BEFORE anything is built
    local lrc
    logo_prepare "$src"; lrc=$?
    if (( lrc == 1 )); then
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "SKIPPED (no logo removed)" "$src" ""
      return 0
    elif (( lrc != 0 )); then
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (logo)" "$src" ""
      tally fail; return 1
    fi
  fi
  if [[ -n $FS_MODE ]]; then          # find and follow the frame BEFORE anything is built
    local frc
    fs_prepare "$src"; frc=$?
    if (( frc == 1 )); then
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "SKIPPED (no frame found)" "$src" ""
      return 0
    elif (( frc != 0 )); then
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (frame)" "$src" ""
      tally fail; return 1
    fi
  fi
  if (( ENH_MODE )); then              # look at the video and plan the chain BEFORE anything is built
    if ! enh_prepare "$src"; then
      add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (enhance plan)" "$src" ""
      tally fail; return 1
    fi
  fi
  TMPD=$(mktemp -d) || { err "Cannot create temp dir."; [[ -n $LGD ]] && rm -rf -- "$LGD"; [[ -n $FSD ]] && rm -rf -- "$FSD"; return 1; }
  (( LOGO_MODE )) && logo_install "$TMPD"
  [[ -n $FS_MODE ]] && fs_install "$TMPD"
  dst=$(unique_out "$src")
  if (( CT_STAGE )); then
    out_tmp "$dst" "$in_sz"; tmp=$OT_TMP          # built locally, moved at the end
  else
    tmp="$dst.$BASHPID.part"; OT_DIRECT=0          # MKV needs no faststart pass
  fi
  CUR_TMP=$tmp
  [[ -n $BATCH_TMP && $fidx -gt 0 ]] && printf '%s\n' "$tmp" > "$BATCH_TMP/part_$fidx"

  # ---- subtitle handling (v2.0)
  if [[ $SUB_MODE == soft ]]; then
    if [[ -n $SUB_FILE && -f $SUB_FILE ]]; then srt=$SUB_FILE
    else srt=$(find_srt "$src" 2>/dev/null) || srt=""; fi
    if [[ -z $srt ]]; then
      warn "No matching .srt found - nothing embedded."
    else
      [[ -n $CT_SUBS ]] && info "Embedding subtitles: $(basename -- "$srt")"
      sub_stage_text "$srt" "$TMPD/sub.srt" "$SUB_LANG"
      if awk -v s="${TRIM_START:-0}" 'BEGIN{ exit !(s+0 > 0) }'; then
        shift_srt "$TMPD/sub.srt" "$TMPD/sub2.srt" "${TRIM_START:-0}" && mv -f "$TMPD/sub2.srt" "$TMPD/sub.srt" \
          && info "Subtitles re-timed to match the trim start."
      fi
      srt="$TMPD/sub.srt"
    fi
  fi
  setup_burn "$src" && subfilter=$SUBFILTER

  keepsubs=$KEEP_SUBS
  if [[ -z $CT_SUBS ]]; then
    (( ex_nsubs > 0 || ${#srt} > 0 )) && warn "${OUT_EXT^^} cannot hold subtitles - they are left out (use MKV/MP4 to keep them)."
    keepsubs=0; srt=""
  fi
  if (( keepsubs )) && (( ex_nsubs > 0 )) && (( ex_bad )) && [[ $CT_FMT != matroska ]]; then   # MKV holds PGS / VobSub as they are
    warn "Bitmap subtitles (PGS/DVD) cannot be copied to this container - dropping them."
    keepsubs=0
  fi
  [[ -n $subfilter ]] && keepsubs=0   # burned subtitles replace tracks

  maps=(-map 0:v:0 -map '0:a?')
  (( keepsubs )) && maps+=(-map '0:s?')
  [[ -z $CT_SUBS ]] && maps+=(-sn)
  if [[ -n $srt ]]; then
    extarg=(-i "$srt")
    maps+=(-map 1:0)
  fi
  [[ -n $CT_SUBS ]] && scodec=(-c:s "$CT_SUBS")
  if [[ $CT_FMT == matroska ]] && (( keepsubs )) && (( ex_nsubs > 0 )); then
    maps+=(-map '0:t?')                           # attached fonts (styled ASS needs them)
    if sub_inspect "$src"; then mkv_sub_copy_args; scodec=("${MKV_SC[@]}"); fi   # existing tracks copied as they are (ASS style, PGS, VobSub)
  fi
  if [[ -n $srt ]]; then
    subn=0; (( keepsubs )) && subn=$ex_nsubs      # index of the NEW track among kept subtitle tracks
    [[ $CT_FMT == matroska ]] && scodec+=("-c:s:$subn" srt)
    local sublang=$SUB_LANG
    [[ $OUT_EXT == mp4 || $OUT_EXT == mov || $OUT_EXT == mkv ]] && sublang=$(lang3 "$sublang")
    submeta=(-metadata:s:s:$subn language="$sublang")
  fi

  fmt=(-f "$CT_FMT"); fast=()
  (( CT_FAST )) && fast=(-movflags +faststart)
  (( OT_DIRECT )) && fast=()

  CROP_VF=""; (( AUTOCROP )) && [[ -z $FS_MODE ]] && (( ! ENH_MODE )) && autocrop_find "$src"
  case $SRC_FIELD in tt|bb|tb|bt) (( DEINT )) && printf '  %sInterlaced picture - deinterlacing%s\n' "$C_D" "$C_0";; esac
  vf=$(build_vf)
  [[ -n $subfilter ]] && vf="${vf:+$vf,}$subfilter"
  VFARG=(); [[ -n $vf ]] && VFARG=(-vf "$vf")
  if [[ -n $FS_GRAPH ]]; then printf '%s' "$vf" > "$TMPD/vf.txt"; VFARG=(-filter_script:v vf.txt); fi   # one filter per picture: too long for a command line
  build_aenc
  META=(); (( STRIP_META )) && META=(-map_metadata -1 -map_chapters -1)

  if (( passes == 2 )); then
    build_venc p1 "$br"
    ( cd "$TMPD" && run_ffmpeg "pass 1/2" 1 2 "${IN_OPTS[@]}" -i "$src" -map 0:v:0 "${VFARG[@]}" "${VENC[@]}" -an -f null /dev/null )
    rc=$?
    if (( rc == 0 )); then
      build_venc p2 "$br"
      ( cd "$TMPD" && run_ffmpeg "pass 2/2" 2 2 "${IN_OPTS[@]}" -i "$src" "${extarg[@]}" "${maps[@]}" "${VFARG[@]}" "${VENC[@]}" \
        "${AENC[@]}" "${scodec[@]}" "${submeta[@]}" "${META[@]}" "${fast[@]}" "${fmt[@]}" -max_muxing_queue_size 2048 "$tmp" )
      rc=$?
    fi
  else
    build_venc single "$br"
    ( cd "$TMPD" && run_ffmpeg "" 1 1 "${IN_OPTS[@]}" -i "$src" "${extarg[@]}" "${maps[@]}" "${VFARG[@]}" "${VENC[@]}" \
      "${AENC[@]}" "${scodec[@]}" "${submeta[@]}" "${META[@]}" "${fast[@]}" "${fmt[@]}" -max_muxing_queue_size 2048 "$tmp" )
    rc=$?
  fi
  rm -rf "$TMPD"; TMPD=""; LOGO_GRAPH=""; FS_GRAPH=""; FS_ALPHA=0; ENH_VF=""

  if (( rc != 0 )) || [[ ! -s $tmp ]]; then
    err "ffmpeg failed (exit $rc). Last log lines:"
    tail -n 6 "${LOGF:-$LOG}" | sed 's/^/    /' >&2
    rm -f -- "$tmp"; CUR_TMP=""
    [[ -n $BATCH_TMP && -f $BATCH_TMP/part_$fidx ]] && rm -f -- "$BATCH_TMP/part_$fidx"
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED" "$src" ""
    tally fail; return 1
  fi
  claim_file "$dst"; dst=$CLAIMED
  if ! commit_out "$tmp" "$dst"; then
    err "Could not move the output into place (destination writable? enough space?)."
    rm -f -- "$tmp" 2>/dev/null; CUR_TMP=""
    [[ -n $BATCH_TMP && -f $BATCH_TMP/part_$fidx ]] && rm -f -- "$BATCH_TMP/part_$fidx"
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED (move)" "$src" ""
    tally fail; return 1
  fi
  CUR_TMP=""
  [[ -n $BATCH_TMP && -f $BATCH_TMP/part_$fidx ]] && rm -f -- "$BATCH_TMP/part_$fidx"

  out_sz=$(fsize "$dst"); LAST_OUT=$dst
  saved=$(awk -v a="$in_sz" -v b="$out_sz" 'BEGIN{ d=(1-b/a)*100; printf "%s%.0f%%", (d>=0 ? "-" : "+"), (d>=0 ? d : -d) }')
  status="OK"
  odur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$dst" 2>/dev/null | head -n1)
  if ! awk -v a="${odur:-0}" -v b="$EDUR" 'BEGIN{ d=a-b; if (d<0) d=-d; exit !(d<=2.5) }'; then
    status="CHECK (duration differs)"; warn "Output duration differs from expected - please check the file."
  fi
  if (( out_sz >= in_sz )); then
    status="OK (not smaller)"; warn "Output is not smaller than the original. Try a higher CRF or lower resolution."
  fi
  if (( TARGET_MB > 0 && out_sz > TARGET_MB * 1000000 )); then
    warn "Output is slightly over the ${TARGET_MB} MB target. Re-run with a smaller target."
  fi
  ok "$(basename -- "$dst")  $(human "$in_sz") -> $(human "$out_sz")  (${saved})"
  if (( DELETE_ORIG )) && [[ $status == "OK" && -z $TRIM_START$TRIM_END ]]; then
    info "  Checking the whole output before deleting the original ..."
    if compress_decode_ok "$dst"; then rm -f -- "$src" && ok "Output decodes completely - original deleted."
    else warn "The output has decoding errors - the ORIGINAL IS KEPT."; fi
  fi
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$dst" >/dev/null 2>&1 & }
  tally ok "$in_sz" "$out_sz"
  add_result "$name" "$(human "$in_sz")" "$(human "$out_sz")" "${saved}" "$(fmt_time $(( SECONDS - t0 )))" "$status" "$src" "$dst"
  return 0
}
done_output() {   # $1 src -> echo the finished output of an earlier run (needs EDUR); 1 = none
  local src=$1 dir base out od
  dir=${OUTDIR:-$(dirname -- "$src")}
  base=$(basename -- "$src"); base=${base%.*}
  out="$dir/${base}${SUFFIX}.$OUT_EXT"
  [[ -s $out ]] || return 1
  od=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$out" 2>/dev/null | head -n1)
  awk -v a="${od:-0}" -v b="$EDUR" 'BEGIN{ d=a-b; if (d<0) d=-d; exit !(d<=2.5) }' || return 1
  printf '%s' "$out"
}
is_vc_output() {   # 0 = this file name looks like something vc itself produced
  local b=${1##*/}; b=${b%.*}
  [[ -n $SUFFIX && $b == *"$SUFFIX" ]] && return 0
  case $b in *_repaired|*_fixed|*_shifted|*_subbed|*_burned|*_nosub|*_compare|*_compressed|*_nologo|*_stab|*_enhanced) return 0;; esac
  return 1
}

# ---------------------------------------------------------------- batch run ---
wake_lock()   { if command -v termux-wake-lock >/dev/null 2>&1; then termux-wake-lock; WAKE=1; fi; }
wake_unlock() { if (( WAKE )) && command -v termux-wake-unlock >/dev/null 2>&1; then termux-wake-unlock; WAKE=0; fi; }
notify() {
  if command -v termux-notification >/dev/null 2>&1; then
    ( timeout 8 termux-notification --title "VidCompress" --content "$1" >/dev/null 2>&1 & )
  fi
}


par_reap() {   # drop finished jobs from PIDS/PIDX, print what they said
  local k p keep_p=() keep_i=() idx
  for k in "${!PIDS[@]}"; do
    p=${PIDS[k]}; idx=${PIDX[k]}
    if kill -0 "$p" 2>/dev/null; then keep_p+=("$p"); keep_i+=("$idx")
    else
      wait_pid "$p" >/dev/null
      printf '\r\033[K'
      [[ -s $BATCH_TMP/out_$idx ]] && cat "$BATCH_TMP/out_$idx"
    fi
  done
  PIDS=("${keep_p[@]}"); PIDX=("${keep_i[@]}")
}
par_progress() {   # one moving line: overall bar, then every running job
  local k idx meta chunk t sp pct line="" edur pi pt tail sum=0 fin all
  [[ -t 1 ]] || return 0
  for k in "${!PIDX[@]}"; do
    idx=${PIDX[k]}; pct="..."; sp=""
    if [[ -s $BATCH_TMP/prog_$idx.meta ]] && read -r edur pi pt < "$BATCH_TMP/prog_$idx.meta" && (( edur > 0 )); then
      chunk=$(tail -c 1500 "$BATCH_TMP/prog_$idx" 2>/dev/null)
      t=${chunk##*out_time_us=}; t=${t%%$'\n'*}
      if [[ $chunk == *out_time_us=* && $t =~ ^[0-9]+$ ]]; then
        (( t > edur )) && t=$edur
        pct="$(( ((pi - 1) * edur + t) * 100 / (pt * edur) ))%"
      fi
    fi
    [[ $pct == *% ]] && sum=$(( sum + ${pct%\%} ))
    line+="${line:+ · }#$idx $pct"
  done
  fin=$(( ${PAR_STARTED:-0} - ${#PIDX[@]} )); (( fin < 0 )) && fin=0
  all=$(( (fin * 100 + sum) / PAR_N ))
  ui_mmss $(( SECONDS - BATCH_T0 ))
  ui_line "$fin/$PAR_N done" "$all" "$UI_T · $line"
}
par_batch() {   # runs JOBFN over SELECTED, up to PARALLEL_JOBS at a time, with a live progress line
  local n=${#SELECTED[@]} i=0 f jobs=$PARALLEL_JOBS
  local -a PIDS=() PIDX=()
  PAR_N=$n
  (( jobs > n )) && jobs=$n
  for f in "${SELECTED[@]}"; do
    i=$(( i + 1 )); PAR_STARTED=$(( i - 1 ))
    while (( ${#PIDS[@]} >= jobs )); do
      par_reap
      (( ${#PIDS[@]} >= jobs )) && { par_progress; sleep 0.25; }
    done
    printf '\r\033[K%s[%d/%d] %s%s\n' "$C_B" "$i" "$n" "$(trunc "$(basename -- "$f")")" "$C_0"
    (
      SIMPLE=1 LOGF="$BATCH_TMP/log_$i" STATS="$BATCH_TMP/stats" RESULT_FILE="$BATCH_TMP/results" PROG_FILE="$BATCH_TMP/prog_$i"
      "$JOBFN" "$f" "$i" "$n"
    ) >"$BATCH_TMP/out_$i" 2>&1 &
    PIDS+=($!); PIDX+=("$i")
  done
  PAR_STARTED=$n
  while (( ${#PIDS[@]} > 0 )); do
    par_reap
    (( ${#PIDS[@]} > 0 )) && { par_progress; sleep 0.25; }
  done
  printf '\r\033[K'
}
_job_compress() { compress_file "$1" "$2" "$3"; }
_job_queue()    { REPAIR_AUTO=1 "$QFN" "$1" "[$2/$3] "; }
run_batch() {
  (( ${#SELECTED[@]} )) || { err "No videos selected."; return 1; }
  case $CODEC in
    hw265|hw264)
      have_enc "$(hw_encoder_name)" || { err "Hardware encoder '$(hw_encoder_name)' is not available in this ffmpeg build."
        err "Pick x265, x264 or av1 instead (Settings > 1)."; return 1; };;
    av1)
      have_enc libsvtav1 || { err "This ffmpeg build has no libsvtav1 (AV1) encoder."
        err "Update ffmpeg or pick x265/x264 (Settings > 1)."; return 1; };;
  esac
  # hardware encoders are light on CPU - use 2 parallel jobs automatically
  if (( PARALLEL_JOBS <= 1 )) && [[ $CODEC == hw* ]] && (( $(nproc 2>/dev/null || echo 4) >= 6 )); then
    PARALLEL_JOBS=2; info "Hardware encoder detected: using 2 parallel jobs automatically."
  fi
  mkdir -p "$CONF_DIR"; : > "$LOG"
  RESULTS=(); N_OK=0; N_FAIL=0; TOTAL_IN=0; TOTAL_OUT=0; BATCH_T0=$SECONDS
  BATCH_TMP=$(mktemp -d) || { err "Cannot create temp dir."; return 1; }
  wake_lock
  [[ -z $VC_NOSTAGE ]] && stage_root   # one shared build area: parallel children inherit it
  detect_ff_caps
  calc_threads "$PARALLEL_JOBS"        # parallel jobs split the CPU instead of fighting for it
  (( PIN_N > 0 )) && info "CPU: $PIN_NOTE, ${THREADS_PER_JOB} thread(s) per job"
  local i=0 n=${#SELECTED[@]} f st a b
  (( n == 1 )) && calc_threads 1           # one file: use the whole CPU, with the normal progress bar
  if (( PARALLEL_JOBS > 1 && n > 1 )); then
    info "Parallel mode: up to $PARALLEL_JOBS files at once ($n total, $THREADS_PER_JOB threads each)"
    JOBFN=_job_compress par_batch
    [[ -f $BATCH_TMP/results ]] && mapfile -t RESULTS < "$BATCH_TMP/results"
    if [[ -f $BATCH_TMP/stats ]]; then
      while read -r st a b; do
        case $st in
          ok)   N_OK=$(( N_OK + 1 )); TOTAL_IN=$(( TOTAL_IN + a )); TOTAL_OUT=$(( TOTAL_OUT + b ));;
          fail) N_FAIL=$(( N_FAIL + 1 ));;
        esac
      done < "$BATCH_TMP/stats"
    fi
    cat "$BATCH_TMP"/log_* >> "$LOG" 2>/dev/null
  else
    for f in "${SELECTED[@]}"; do
      (( n > 1 )) && ui_overall "$i" "$n"
      i=$(( i + 1 ))
      printf '\n%s[%d/%d] %s%s\n' "$C_B" "$i" "$n" "$(trunc "$(basename -- "$f")")" "$C_0"
      compress_file "$f" "$i" "$n"
    done
  fi
  rm -rf "$BATCH_TMP"; BATCH_TMP=""
  wake_unlock
  print_summary
  notify "Finished: $N_OK ok, $N_FAIL failed"
  (( N_FAIL == 0 ))
}

print_summary() {
  local r name old new pct tm st src dst
  printf '\n%s== Summary ==%s\n' "$C_B" "$C_0"
  for r in "${RESULTS[@]}"; do
    IFS=$'\t' read -r name old new pct tm st src dst <<<"$r"
    printf '%s\n    %s -> %s  %s  [%s]  %s\n' "$(trunc "$name")" "$old" "$new" "$pct" "$tm" "$st"
  done
  if (( N_OK > 0 )); then
    printf '\n%sTotal:%s %s -> %s  (saved %s)\n' "$C_B" "$C_0" "$(human "$TOTAL_IN")" "$(human "$TOTAL_OUT")" \
      "$(human $(( TOTAL_IN - TOTAL_OUT )))"
  fi
  (( BATCH_T0 > 0 )) && printf '%sTime :%s %s\n' "$C_B" "$C_0" "$(fmt_time $(( SECONDS - BATCH_T0 )))"
  printf 'Done: %d ok, %d failed.  Log: %s\n' "$N_OK" "$N_FAIL" "$(pretty "$LOG")"
  (( N_FAIL > 0 )) && info "Copy an error report for support:  menu g, or  vc --report"
}

# ------------------------------------------------------ size estimate (test) ---
estimate_size() {
  (( ${#SELECTED[@]} )) || { warn "Select a video first."; return; }
  local src=${SELECTED[0]} slen sstart full tmp sz est br="" vf subfilter=""
  probe "$src" || return
  calc_edur || { err "Trim range is outside the video."; return; }
  full=$EDUR
  if (( TARGET_MB > 0 )); then info "Target-size mode: output will be about ${TARGET_MB} MB."; return; fi
  [[ $CODEC == hw* ]] && br=$VBR
  slen=$(awk -v d="$full" 'BEGIN{ printf "%.1f", (d > 25) ? 20 : d }')
  sstart=$(awk -v d="$full" -v t="${TRIM_START:-0}" 'BEGIN{ s=d/2-10; if (s<0) s=0; printf "%.1f", t+s }')
  info "Encoding a ${slen}s test sample from the middle of: $(basename -- "$src")"
  TMPD=$(mktemp -d) || return
  mkdir -p "$CONF_DIR"; : > "$LOG"
  EDUR=$slen; tmp="$TMPD/sample.mp4"
  setup_burn "$src" && subfilter=$SUBFILTER
  vf=$(build_vf)
  [[ -n $subfilter ]] && vf="${vf:+$vf,}$subfilter"
  VFARG=(); [[ -n $vf ]] && VFARG=(-vf "$vf")
  build_aenc; build_venc single "$br"
  ( cd "$TMPD" && run_ffmpeg "" 1 1 -ss "$sstart" -t "$slen" -i "$src" -map 0:v:0 -map '0:a?' "${VFARG[@]}" "${VENC[@]}" "${AENC[@]}" -f mp4 "$tmp" )
  if [[ -s $tmp ]]; then
    sz=$(fsize "$tmp")
    est=$(awk -v s="$sz" -v f="$full" -v l="$slen" 'BEGIN{ printf "%d", s*f/l }')
    ok "Estimated output: ~$(human "$est")  (original: $(human "$(fsize "$src")"))  - rough, about +/-20%"
  else
    err "Test encode failed."; tail -n 5 "$LOG" >&2
  fi
  rm -rf "$TMPD"; TMPD=""
}

# ---------------------------------------------------------- file selection ---
list_videos() {
  find -H "$1" -maxdepth 1 -type f -regextype posix-extended -iregex ".*\.($VIDEO_EXT)" \
    -printf '%T@\t%p\n' 2>/dev/null | sort -rn | cut -f2-
}
list_videos_sz() {   # "size<TAB>path" lines, newest first (one find, no per-file stat)
  find -H "$1" -maxdepth 1 -type f -regextype posix-extended -iregex ".*\.($VIDEO_EXT)" \
    -printf '%T@\t%s\t%p\n' 2>/dev/null | sort -rn | cut -f2-
}
add_sel() {
  local f x; f=$(readlink -f -- "$1")
  for x in "${SELECTED[@]}"; do [[ $x == "$f" ]] && return 0; done
  SELECTED+=("$f")
}
add_path() {
  local p=$1
  p=${p#[\'\"]}; p=${p%[\'\"]}; p=${p/#\~/$HOME}
  if [[ -d $p ]]; then pick_from_dir "$p"
  elif [[ -f $p ]]; then add_sel "$p"; ok "Added: $(basename -- "$p")"
  else err "Not found: $p"; fi
}
pick_from_dir() {
  local dir=$1 files=() sizes=() ans toks tok lo hi n added f i line
  while IFS= read -r line; do
    [[ -n $line ]] || continue
    sizes+=("${line%%$'\t'*}"); files+=("${line#*$'\t'}"); SZC[${line#*$'\t'}]=${line%%$'\t'*}
  done < <(list_videos_sz "$dir" | head -n 60)
  if (( ${#files[@]} == 0 )); then warn "No videos in $(pretty "$dir")"; return 1; fi
  while true; do
    printf '\n%s%s%s  (newest first)\n' "$C_B" "$(pretty "$dir")" "$C_0"
    for i in "${!files[@]}"; do
      printf ' %2d) %8s  %s\n' $(( i + 1 )) "$(human "${sizes[i]}")" "$(trunc "${files[i]##*/}")"
    done
    echo "Numbers (e.g. 1 3 5-7), a = all, b = back"
    read -r -p "> " ans || return 1
    case ${ans,,} in
      b|"") return 1;;
      a) for f in "${files[@]}"; do add_sel "$f"; done; ok "Added ${#files[@]} video(s)."; return 0;;
    esac
    read -ra toks <<<"$ans"; added=0
    for tok in "${toks[@]}"; do
      if [[ $tok =~ ^[0-9]+$ ]]; then lo=$tok; hi=$tok
      elif [[ $tok =~ ^([0-9]+)-([0-9]+)$ ]]; then lo=${BASH_REMATCH[1]}; hi=${BASH_REMATCH[2]}
      else continue; fi
      for (( n = lo; n <= hi; n++ )); do
        if (( n >= 1 && n <= ${#files[@]} )); then add_sel "${files[n-1]}"; added=$(( added + 1 )); fi
      done
    done
    if (( added > 0 )); then ok "Added $added video(s)."; return 0; else warn "Nothing matched."; fi
  done
}

# --- v2.0: real folder browser -----------------------------------------------
browse_folders() {
  local cur ans i rel v root line rest p child n showall=0 hid pc
  local -a vids=() vsz=() dirs=() order=() alld=()
  local -A cnt=()
  fv_root; root=$FV_ROOT; cur=$root
  (( ${#FV_ALL[@]} )) || fv_scan
  while true; do
    # video counts per sub-folder come from the scan (no extra work); folders are fresh from disk
    cnt=(); order=()
    for line in "${FV_ALL[@]}"; do
      rest=${line#*$'\t'}; p=${rest#*$'\t'}
      [[ $p == "$cur"/* ]] || continue
      child=${p#"$cur"/}; [[ $child == */* ]] || continue
      child=${child%%/*}
      if [[ -z ${cnt[$child]+x} ]]; then order+=("$child"); cnt[$child]=0; fi
      cnt[$child]=$(( cnt[$child] + 1 ))
    done
    mapfile -t alld < <(find -H "$cur" -mindepth 1 -maxdepth 1 -type d ! -name '.*' -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
    dirs=(); hid=0
    for child in "${order[@]}"; do
      for p in "${alld[@]}"; do [[ $p == "$child" ]] && { dirs+=("$child"); break; }; done
    done
    for p in "${alld[@]}"; do
      [[ -n ${cnt[$p]+x} ]] && continue
      if (( showall || ${#FV_ALL[@]} == 0 )); then dirs+=("$p"); else hid=$(( hid + 1 )); fi
    done
    vids=(); vsz=()
    while IFS= read -r line; do
      [[ -n $line ]] || continue
      vsz+=("${line%%$'\t'*}"); vids+=("${line#*$'\t'}"); SZC[${line#*$'\t'}]=${line%%$'\t'*}
    done < <(list_videos_sz "$cur" | head -n 40)
    clear_screen
    printf '%s== Browse folders ==%s\n\n' "$C_B" "$C_0"
    printf ' %s\n\n' "$(pretty "$cur")"
    for (( i = 0; i < ${#dirs[@]} && i < 30; i++ )); do
      pc=${cnt[${dirs[i]}]-0}
      if (( pc > 0 )); then printf ' %-4s %s/   %s%d video%s%s\n' "d$(( i + 1 ))" "$(trunc "${dirs[i]}")" "$C_D" "$pc" "$( (( pc == 1 )) || echo s )" "$C_0"
      else printf ' %-4s %s/\n' "d$(( i + 1 ))" "$(trunc "${dirs[i]}")"; fi
    done
    (( ${#dirs[@]} > 30 )) && printf '  %s... %d more folders%s\n' "$C_D" $(( ${#dirs[@]} - 30 )) "$C_0"
    (( hid > 0 )) && printf '  %s(%d folder(s) without videos hidden - x shows them)%s\n' "$C_D" "$hid" "$C_0"
    (( ${#dirs[@]} > 0 || hid > 0 )) && echo
    for i in "${!vids[@]}"; do
      printf ' %3d) %8s  %s\n' $(( i + 1 )) "$(human "${vsz[i]}")" "$(trunc "${vids[i]##*/}")"
    done
    (( ${#vids[@]} == 0 )) && echo "  (no videos directly in this folder)"
    echo
    echo " number = pick video     d<n> = open folder"
    echo " a = add all videos here  aa = add ALL inside (sub-folders too)"
    echo " u = up   x = empty folders on/off   r = rescan"
    echo " p = type a path   b = back"
    read -r -p "> " ans || return
    case ${ans,,} in
      b|"") return;;
      u) if [[ $cur == "$root" ]]; then warn "This is the top of your phone storage."; sleep 1; else cur=$(dirname -- "$cur"); fi;;
      x) showall=$(( 1 - showall ));;
      r) fv_scan;;
      p) ans=$(ask "Path (file or folder)" "")
         [[ -n $ans ]] && { add_path "$ans"; return; };;
      a) if (( ${#vids[@]} > 0 )); then
           for v in "${vids[@]}"; do add_sel "$v"; done
           ok "Added ${#vids[@]} video(s) from this folder."
           return
         else warn "No videos directly here - try aa (everything inside)."; sleep 1; fi;;
      aa) n=0
          for line in "${FV_ALL[@]}"; do
            rest=${line#*$'\t'}; p=${rest#*$'\t'}
            [[ $p == "$cur"/* ]] || continue
            add_sel "$p"; n=$(( n + 1 ))
          done
          if (( n > 0 )); then ok "Added $n video(s) from this folder and its sub-folders."; return
          else warn "No videos found inside (press r to rescan)."; sleep 1; fi;;
      d*)
        rel=${ans#d}; rel=${rel#D}
        if [[ $rel =~ ^[0-9]+$ ]] && (( rel >= 1 && rel <= ${#dirs[@]} )); then
          cur="$cur/${dirs[rel-1]}"
        fi;;
      *)
        if [[ $ans =~ ^[0-9]+$ ]] && (( ans >= 1 && ans <= ${#vids[@]} )); then
          add_sel "${vids[ans-1]}"
          ok "Added: $(basename -- "${vids[ans-1]}")  (${#SELECTED[@]} in queue)"
        fi;;
    esac
  done
}

# ================================================== EASY VIDEO FINDER (v2.5)
fv_root() {   # top of the phone's shared storage -> FV_ROOT (as typed) and FV_REAL (links resolved)
  if   [[ -d $HOME/storage/shared ]]; then FV_ROOT="$HOME/storage/shared"
  elif [[ -d /sdcard ]];              then FV_ROOT=/sdcard
  elif [[ -d /storage/emulated/0 ]];  then FV_ROOT=/storage/emulated/0
  else FV_ROOT=$HOME; fi
  FV_REAL=$(readlink -f -- "$FV_ROOT" 2>/dev/null) || FV_REAL=$FV_ROOT
  [[ -n $FV_REAL ]] || FV_REAL=$FV_ROOT
}
fv_scan() {   # one pass over the phone's shared storage -> FV_ALL ("epoch<TAB>size<TAB>path", newest first)
  local -a roots=()
  local line
  fv_root; roots=("$FV_ROOT")
  FV_ALL=()
  printf '  %sLooking for videos on your phone...%s' "$C_D" "$C_0"
  while IFS= read -r line; do
    [[ $line =~ $FIND_LINE ]] && FV_ALL+=("$line")
  done < <(timeout 120 find -H "${roots[@]}" -maxdepth 9 \
      \( -name '.*' -o -iname cache -o -iname thumbnails -o -path '*/Android/data' -o -path '*/Android/obb' \) -prune -o \
      -type f -regextype posix-extended -iregex ".*\.($VIDEO_EXT)" -size +100k -printf '%T@\t%s\t%p\n' 2>/dev/null | sort -rn)
  printf '\r\033[K'
}
fv_age() {   # epoch -> AGE_TXT
  local t=${1%%.*} now=${EPOCHSECONDS:-0} d
  if (( now == 0 )); then printf -v AGE_TXT '%(%Y-%m-%d)T' "$t"; return 0; fi
  d=$(( (now - t) / 86400 ))
  if   (( d <= 0 )); then AGE_TXT="today"
  elif (( d == 1 )); then AGE_TXT="yesterday"
  elif (( d < 7 ));  then AGE_TXT="$d days ago"
  else printf -v AGE_TXT '%(%Y-%m-%d)T' "$t"; fi
}
find_videos() {   # $1 = multi (default: add to the queue) | one (sets PICK_RESULT)
  local mode=${1:-multi} page=0 per=8 q="" ans i n tot line path size mt rest dir lbl mark hidden tok lo hi added sel first last real
  local -a view=() toks=()
  PICK_RESULT=""
  (( ${#FV_ALL[@]} )) || fv_scan
  while true; do
    view=(); hidden=0
    for line in "${FV_ALL[@]}"; do
      rest=${line#*$'\t'}; path=${rest#*$'\t'}
      if [[ -n $q ]]; then
        [[ ${path,,} == *"${q,,}"* ]] || continue
      elif is_vc_output "$path"; then hidden=$(( hidden + 1 )); continue; fi
      view+=("$line")
    done
    tot=${#view[@]}
    (( page * per >= tot )) && page=0
    first=$(( page * per )); last=$(( first + per )); (( last > tot )) && last=$tot
    clear_screen
    if [[ $mode == one ]]; then printf '%sPick ONE video%s' "$C_B" "$C_0"; else printf '%sYour videos%s  (newest first)' "$C_B" "$C_0"; fi
    printf '\n %d found%s' "$tot" "${q:+ for \"$q\"}"
    (( ${#SELECTED[@]} )) && [[ $mode != one ]] && printf '   |   in queue: %d' "${#SELECTED[@]}"
    printf '\n'
    (( hidden )) && printf ' %s%d already-compressed file(s) hidden%s\n' "$C_D" "$hidden" "$C_0"
    echo
    if (( tot == 0 )); then
      echo "  Nothing found. Try another word, or: r = scan again,"
      echo "  f = browse folders, p = type a path."
    fi
    for (( i = first; i < last; i++ )); do
      line=${view[i]}; mt=${line%%$'\t'*}; rest=${line#*$'\t'}; size=${rest%%$'\t'*}; path=${rest#*$'\t'}
      SZC[$path]=$size
      fv_age "$mt"
      dir=${path%/*}; lbl=${dir##*/}; dir=${dir%/*}
      case ${dir##*/} in shared|0|emulated|storage|sdcard|"") ;; *) lbl="${dir##*/}/$lbl";; esac
      real=$path; [[ $path == "$FV_ROOT"/* ]] && real=$FV_REAL${path#"$FV_ROOT"}
      mark=" "; for sel in "${SELECTED[@]}"; do [[ $sel == "$real" || $sel == "$path" ]] && mark="✔"; done
      printf ' %s%2d) %8s  %s  %s\n' "$mark" $(( i + 1 )) "$(human "$size")" "$AGE_TXT" "$(trunc "$lbl")"
      printf '        %s\n' "$(trunc "${path##*/}")"
    done
    (( tot > last )) && printf '\n  %s...%d more: type m%s\n' "$C_D" $(( tot - last )) "$C_0"
    echo
    if [[ $mode == one ]]; then
      echo " number = pick     word = search     m = more"
      echo " f = folders   p = type a path   b = cancel"
    else
      echo " numbers = pick (1 3 5-7)   word = search"
      printf ' m = more   a = pick ALL %d   s = START now\n' "$tot"
      echo " f = folders   p = type a path   d = done"
    fi
    read -r -p "> " ans || return 1
    case ${ans,,} in
      b|d|"") if [[ $mode == one ]]; then return 1; else return 0; fi;;
      m) page=$(( page + 1 ));;
      r) fv_scan; q=""; page=0;;
      f) if [[ $mode == one ]]; then warn "Use p to type a path, or pick a number."; sleep 1
         else browse_folders; fi;;
      p) ans=$(ask "Path (file or folder)" "")
         ans=${ans#[\'\"]}; ans=${ans%[\'\"]}; ans=${ans/#\~/$HOME}
         if [[ $mode == one ]]; then
           if [[ -f $ans ]]; then PICK_RESULT=$(readlink -f -- "$ans"); return 0; fi
           [[ -n $ans ]] && { warn "Not found: $ans"; sleep 1; }
         else [[ -n $ans ]] && add_path "$ans"; fi;;
      a) if [[ $mode != one ]]; then
           if (( tot == 0 )); then warn "Nothing to add."; sleep 1
           elif (( tot > 40 )) && ! yesno "Add all $tot videos to the queue?" y; then :
           else
             for (( i = 0; i < tot; i++ )); do line=${view[i]}; add_sel "${line#*$'\t'*$'\t'}"; done
             ok "Added all $tot video(s) - ${#SELECTED[@]} in the queue."; sleep 1
           fi
         fi;;
      s) if [[ $mode != one ]]; then
           if (( ${#SELECTED[@]} )); then start_flow; return 0; else warn "Pick at least one video first."; sleep 1; fi
         fi;;
      /*) q=${ans#/}; page=0;;
      *)
        if [[ $ans =~ ^[0-9][0-9\ ,-]*$ ]]; then
          read -ra toks <<<"${ans//,/ }"; added=0
          for tok in "${toks[@]}"; do
            if [[ $tok =~ ^[0-9]+$ ]]; then lo=$tok; hi=$tok
            elif [[ $tok =~ ^([0-9]+)-([0-9]+)$ ]]; then lo=${BASH_REMATCH[1]}; hi=${BASH_REMATCH[2]}
            else continue; fi
            for (( n = lo; n <= hi; n++ )); do
              if (( n >= 1 && n <= tot )); then
                line=${view[n-1]}; path=${line#*$'\t'*$'\t'}
                if [[ $mode == one ]]; then PICK_RESULT=$path; return 0; fi
                add_sel "$path"; added=$(( added + 1 ))
              fi
            done
          done
          (( added > 0 )) && { ok "Added $added video(s) - ${#SELECTED[@]} in the queue."; sleep 1; }
        else
          q=$ans; page=0
        fi;;
    esac
  done
}
choose_videos() {
  find_videos multi
}

# --- v2.0: queue management ---------------------------------------------------
queue_menu() {
  local c i n
  while true; do
    clear_screen
    n=${#SELECTED[@]}
    sum_sizes
    ui_title "Queue" "$n file(s), $(human "$SEL_BYTES")"
    if (( n == 0 )); then
      echo "  (empty - choose videos first)"
    else
      for i in "${!SELECTED[@]}"; do
        fsize_v "${SELECTED[i]}"
        printf ' %2d) %8s  %s\n' $(( i + 1 )) "$(human "$FSZ")" "$(trunc "$(pretty "${SELECTED[i]}")")"
      done
    fi
    printf '\n  r) remove one   c) clear   b) back\n'
    read -r -p "> " c || return
    case $c in
      r|R) c=$(ask "Number to remove" "")
           if [[ $c =~ ^[0-9]+$ ]] && (( c >= 1 && c <= n )); then
             ok "Removed: $(basename -- "${SELECTED[c-1]}")"
             SELECTED=("${SELECTED[@]:0:c-1}" "${SELECTED[@]:c}")
           else
             warn "Bad number."
           fi;;
      c|C) SELECTED=(); ok "Queue cleared.";;
      b|B|"") return;;
    esac
  done
}

# ---------------------------------------------- v2.0: open / compare / results
open_file() {
  local f=$1
  [[ -f $f ]] || { warn "File not found."; return 1; }
  if command -v termux-open >/dev/null 2>&1 && termux-open "$f" >/dev/null 2>&1; then
    return 0
  fi
  if command -v xdg-open >/dev/null 2>&1 && xdg-open "$f" >/dev/null 2>&1; then
    return 0
  fi
  if [[ -x /system/bin/am ]]; then
    /system/bin/am start -a android.intent.action.VIEW -t "video/*" -d "file://$f" >/dev/null 2>&1 && return 0
  fi
  warn "Could not open automatically: $(pretty "$f")"
  return 1
}

compare_info() {   # $1 original  $2 output -> side-by-side info table
  local f1=$1 f2=$2
  local a_sz a_dur a_res a_fps a_br a_ac a_sub b_sz b_dur b_res b_fps b_br b_ac b_sub
  probe "$f1" || return 1
  a_sz=$(fsize "$f1"); a_dur=$DUR
  a_res="${SRC_W}x${SRC_H} ${SRC_VCODEC}"; a_fps=$SRC_FPS
  a_br=${SRC_VBR:-$(awk -v s="$a_sz" -v d="$DUR" 'BEGIN{ if (d+0>0) printf "%d", s*8/d/1000; else print "?" }')}
  a_ac="${SRC_ACODEC:-none}${SRC_ABR:+, ${SRC_ABR} kbps}"
  a_sub=$SRC_NSUBS
  probe "$f2" || return 1
  b_sz=$(fsize "$f2"); b_dur=$DUR
  b_res="${SRC_W}x${SRC_H} ${SRC_VCODEC}"; b_fps=$SRC_FPS
  b_br=${SRC_VBR:-$(awk -v s="$b_sz" -v d="$DUR" 'BEGIN{ if (d+0>0) printf "%d", s*8/d/1000; else print "?" }')}
  b_ac="${SRC_ACODEC:-none}${SRC_ABR:+, ${SRC_ABR} kbps}"
  b_sub=$SRC_NSUBS
  printf '\n%s== Comparison ==%s\n' "$C_B" "$C_0"
  printf ' %-11s %-28s %s\n' "" "ORIGINAL" "OUTPUT"
  printf ' %-11s %-28s %s\n' "Size"      "$(human "$a_sz")" "$(human "$b_sz")"
  printf ' %-11s %-28s %s\n' "Duration"  "$(fmt_time "$a_dur")" "$(fmt_time "$b_dur")"
  printf ' %-11s %-28s %s\n' "Video"     "$a_res" "$b_res"
  printf ' %-11s %-28s %s\n' "Bitrate"   "${a_br} kbps" "${b_br} kbps"
  printf ' %-11s %-28s %s\n' "Frame rate" "${a_fps} fps" "${b_fps} fps"
  printf ' %-11s %-28s %s\n' "Audio"     "$a_ac" "$b_ac"
  printf ' %-11s %-28s %s\n' "Subtitles" "$a_sub track(s)" "$b_sub track(s)"
  printf ' %-11s %-28s %s\n' "Saved"     "" \
    "$(awk -v a="$a_sz" -v b="$b_sz" 'BEGIN{ if (a+0>0) printf "%.1f%%", (1-b/a)*100 }')"
}

compare_video() {   # $1 original  $2 output -> side-by-side sample with labels
  local f1=$1 f2=$2 dur start len out dir base tmp fc lblfont rc
  local -a cfast=()
  probe "$f1" || return 1; dur=$DUR
  len=$(awk -v d="$dur" 'BEGIN{ l=(d<20)?d/2:20; printf "%.1f", l }')
  start=$(awk -v d="$dur" -v l="$len" 'BEGIN{ s=(d-l)/2; if (s<0) s=0; printf "%.1f", s }')
  dir=$(dirname -- "$f2"); base=$(basename -- "$f2"); base=${base%.*}
  out=$(unique_file "$dir" "${base}_compare" "mp4")
  out_tmp "$out" 0; tmp=$OT_TMP; CUR_TMP=$tmp
  cfast=(-movflags +faststart); (( OT_DIRECT )) && cfast=()
  lblfont=$(label_font)
  if [[ -n $lblfont ]]; then
    fc="[0:v]scale=-2:360,setsar=1,drawtext=fontfile=${lblfont}:text='ORIGINAL':x=10:y=8:fontsize=24:fontcolor=white:box=1:boxcolor=black@0.45[l];[1:v]scale=-2:360,setsar=1,drawtext=fontfile=${lblfont}:text='COMPRESSED':x=10:y=8:fontsize=24:fontcolor=white:box=1:boxcolor=black@0.45[r];[l][r]hstack[v]"
  else
    fc="[0:v]scale=-2:360,setsar=1[l];[1:v]scale=-2:360,setsar=1[r];[l][r]hstack[v]"
  fi
  EDUR=$len
  mkdir -p "$CONF_DIR" 2>/dev/null
  info "Creating ${len}s side-by-side comparison (original left, output right)..."
  run_ffmpeg "compare" 1 1 -ss "$start" -t "$len" -i "$f1" -ss "$start" -t "$len" -i "$f2" \
    -filter_complex "$fc" -map "[v]" -an -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
    "${cfast[@]}" -f mp4 "$tmp"
  rc=$?
  CUR_TMP=""
  if (( rc == 0 )) && [[ -s $tmp ]] && commit_out "$tmp" "$out"; then
    COMPARE_OUT=$out
    ok "Comparison video: $(pretty "$out")"
    command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
    return 0
  fi
  rm -f -- "$tmp"
  err "Could not create the comparison video."
  tail -n 4 "$LOG" >&2
  return 1
}

results_menu() {
  (( ${#RESULTS[@]} )) || { warn "No results yet - compress something first."; pause; return; }
  local c num i r_name r_in r_out r_saved r_time r_status r_src r_dst
  while true; do
    clear_screen
    ui_title "Results & Compare"
    for i in "${!RESULTS[@]}"; do
      IFS=$'\t' read -r r_name r_in r_out r_saved r_time r_status r_src r_dst <<<"${RESULTS[i]}"
      printf ' %2d) %-7s %s -> %s  %s  %s\n' $(( i + 1 )) "${r_status%% (*}" "$(trunc "$r_name")" "$r_in" "$r_out" "$r_saved"
    done
    printf '\n 1) Open output in player\n 2) Open original in player\n 3) Compare info (table)\n 4) Make side-by-side comparison video\n 5) Show last log\n b) back\n'
    read -r -p "> " c || return
    case $c in
      1|2|3|4)
        num=$(ask "Which number" "1")
        if [[ $num =~ ^[0-9]+$ ]] && (( num >= 1 && num <= ${#RESULTS[@]} )); then
          IFS=$'\t' read -r r_name r_in r_out r_saved r_time r_status r_src r_dst <<<"${RESULTS[num-1]}"
          case $c in
            1) if [[ -n $r_dst && -f $r_dst ]]; then open_file "$r_dst"; else warn "Output file not found."; fi;;
            2) if [[ -n $r_src && -f $r_src ]]; then open_file "$r_src"; else warn "Original not found (deleted?)."; fi;;
            3) if [[ -n $r_src && -n $r_dst && -f $r_src && -f $r_dst ]]; then compare_info "$r_src" "$r_dst"; else warn "Original or output is missing."; fi;;
            4) if [[ -n $r_src && -n $r_dst && -f $r_src && -f $r_dst ]]; then
                 compare_video "$r_src" "$r_dst" && { yesno "Open the comparison video?" y && open_file "$COMPARE_OUT"; }
               else warn "Original or output is missing."; fi;;
          esac
        else
          warn "Bad number."
        fi
        pause;;
      5) if [[ -s $LOG ]]; then tail -n 40 "$LOG"; else echo "(log is empty)"; fi; pause;;
      b|B|"") return;;
    esac
  done
}

finish_flow() {   # what to do after a batch (configurable: Settings > 20)
  local r r_name r_in r_out r_sv r_tm r_st r_src r_dst
  case $FINISH_ACTION in
    open)
      for r in "${RESULTS[@]}"; do
        IFS=$'\t' read -r r_name r_in r_out r_sv r_tm r_st r_src r_dst <<<"$r"
        if [[ $r_st == OK* && -n $r_dst && -f $r_dst ]]; then open_file "$r_dst"; break; fi
      done;;
    summary) ;;
    *)
      (( NONINTERACTIVE )) && return
      results_menu;;
  esac
}

# ---------------------------------------------------- pick a working target ---
pick_target() {   # sets PICK_RESULT (prints prompts to stdout, not the result)
  PICK_RESULT=""
  local i c p
  if [[ -n $FORCE_TARGET ]]; then PICK_RESULT=$FORCE_TARGET; return 0; fi     # queue runner decides the file
  if (( ${#SELECTED[@]} )); then
    if (( ${#SELECTED[@]} == 1 )); then PICK_RESULT=${SELECTED[0]}; return 0; fi
    echo "Pick a video:"
    for i in "${!SELECTED[@]}"; do printf ' %2d) %s\n' $(( i + 1 )) "$(basename -- "${SELECTED[i]}")"; done
    c=$(ask "Number" "1")
    if [[ $c =~ ^[0-9]+$ ]] && (( c >= 1 && c <= ${#SELECTED[@]} )); then
      PICK_RESULT=${SELECTED[c-1]}; return 0
    fi
    return 1
  fi
  if [[ -t 0 && -t 1 ]]; then
    find_videos one && [[ -n $PICK_RESULT ]] && return 0
    return 1
  fi
  p=$(ask "Path to video" "")
  if [[ -n $p && -f $p ]]; then PICK_RESULT=$(readlink -f -- "$p"); return 0; fi
  warn "Not found: $p"
  return 1
}

# ---- subtitle helpers (v3.5.1) -------------------------------------------------------------
sub_lang_norm() {   # what the person typed -> 2/3-letter language code ("Persian" -> fa, "fa-IR" -> fa, junk -> und)
  local l=${1,,}
  l=${l//[[:space:]]/}; l=${l%%[-_]*}
  case $l in
    persian|farsi|parsi) echo fa; return;;   english) echo en; return;;   arabic) echo ar; return;;
    turkish) echo tr; return;;   kurdish) echo ku; return;;   russian) echo ru; return;;
    german) echo de; return;;    french) echo fr; return;;    spanish) echo es; return;;
    italian) echo it; return;;   hindi) echo hi; return;;     urdu) echo ur; return;;
    chinese) echo zh; return;;   japanese) echo ja; return;;  korean) echo ko; return;;
    "") echo und; return;;
  esac
  if [[ $l =~ ^[a-z]{2,3}$ ]]; then echo "$l"; else echo und; fi
}
sub_has_iconv() { command -v iconv >/dev/null 2>&1; }
_sub_is_utf8_awk() {   # $1 file -> 0 = valid UTF-8 text (pure awk)
  LC_ALL=C awk '
    !/^([\001-\177]|[\302-\337][\200-\277]|\340[\240-\277][\200-\277]|[\341-\354\356\357][\200-\277][\200-\277]|\355[\200-\237][\200-\277]|\360[\220-\277][\200-\277][\200-\277]|[\361-\363][\200-\277][\200-\277][\200-\277]|\364[\200-\217][\200-\277][\200-\277])*$/ { bad = 1; exit }
    END { exit bad }
  ' "$1"
}
sub_cp_table() {   # $1 charset -> the 128 Unicode code points (hex) of bytes 0x80..0xFF; empty = no built-in table
  case ${1,,} in
    cp1250|windows-1250) echo "20ac 0081 201a 0083 201e 2026 2020 2021 0088 2030 0160 2039 015a 0164 017d 0179 0090 2018 2019 201c 201d 2022 2013 2014 0098 2122 0161 203a 015b 0165 017e 017a 00a0 02c7 02d8 0141 00a4 0104 00a6 00a7 00a8 00a9 015e 00ab 00ac 00ad 00ae 017b 00b0 00b1 02db 0142 00b4 00b5 00b6 00b7 00b8 0105 015f 00bb 013d 02dd 013e 017c 0154 00c1 00c2 0102 00c4 0139 0106 00c7 010c 00c9 0118 00cb 011a 00cd 00ce 010e 0110 0143 0147 00d3 00d4 0150 00d6 00d7 0158 016e 00da 0170 00dc 00dd 0162 00df 0155 00e1 00e2 0103 00e4 013a 0107 00e7 010d 00e9 0119 00eb 011b 00ed 00ee 010f 0111 0144 0148 00f3 00f4 0151 00f6 00f7 0159 016f 00fa 0171 00fc 00fd 0163 02d9";;
    cp1251|windows-1251) echo "0402 0403 201a 0453 201e 2026 2020 2021 20ac 2030 0409 2039 040a 040c 040b 040f 0452 2018 2019 201c 201d 2022 2013 2014 0098 2122 0459 203a 045a 045c 045b 045f 00a0 040e 045e 0408 00a4 0490 00a6 00a7 0401 00a9 0404 00ab 00ac 00ad 00ae 0407 00b0 00b1 0406 0456 0491 00b5 00b6 00b7 0451 2116 0454 00bb 0458 0405 0455 0457 0410 0411 0412 0413 0414 0415 0416 0417 0418 0419 041a 041b 041c 041d 041e 041f 0420 0421 0422 0423 0424 0425 0426 0427 0428 0429 042a 042b 042c 042d 042e 042f 0430 0431 0432 0433 0434 0435 0436 0437 0438 0439 043a 043b 043c 043d 043e 043f 0440 0441 0442 0443 0444 0445 0446 0447 0448 0449 044a 044b 044c 044d 044e 044f";;
    cp1252|windows-1252|latin1|iso-8859-1) echo "20ac 0081 201a 0192 201e 2026 2020 2021 02c6 2030 0160 2039 0152 008d 017d 008f 0090 2018 2019 201c 201d 2022 2013 2014 02dc 2122 0161 203a 0153 009d 017e 0178 00a0 00a1 00a2 00a3 00a4 00a5 00a6 00a7 00a8 00a9 00aa 00ab 00ac 00ad 00ae 00af 00b0 00b1 00b2 00b3 00b4 00b5 00b6 00b7 00b8 00b9 00ba 00bb 00bc 00bd 00be 00bf 00c0 00c1 00c2 00c3 00c4 00c5 00c6 00c7 00c8 00c9 00ca 00cb 00cc 00cd 00ce 00cf 00d0 00d1 00d2 00d3 00d4 00d5 00d6 00d7 00d8 00d9 00da 00db 00dc 00dd 00de 00df 00e0 00e1 00e2 00e3 00e4 00e5 00e6 00e7 00e8 00e9 00ea 00eb 00ec 00ed 00ee 00ef 00f0 00f1 00f2 00f3 00f4 00f5 00f6 00f7 00f8 00f9 00fa 00fb 00fc 00fd 00fe 00ff";;
    cp1253|windows-1253) echo "20ac 0081 201a 0192 201e 2026 2020 2021 0088 2030 008a 2039 008c 008d 008e 008f 0090 2018 2019 201c 201d 2022 2013 2014 0098 2122 009a 203a 009c 009d 009e 009f 00a0 0385 0386 00a3 00a4 00a5 00a6 00a7 00a8 00a9 00aa 00ab 00ac 00ad 00ae 2015 00b0 00b1 00b2 00b3 0384 00b5 00b6 00b7 0388 0389 038a 00bb 038c 00bd 038e 038f 0390 0391 0392 0393 0394 0395 0396 0397 0398 0399 039a 039b 039c 039d 039e 039f 03a0 03a1 00d2 03a3 03a4 03a5 03a6 03a7 03a8 03a9 03aa 03ab 03ac 03ad 03ae 03af 03b0 03b1 03b2 03b3 03b4 03b5 03b6 03b7 03b8 03b9 03ba 03bb 03bc 03bd 03be 03bf 03c0 03c1 03c2 03c3 03c4 03c5 03c6 03c7 03c8 03c9 03ca 03cb 03cc 03cd 03ce 00ff";;
    cp1254|windows-1254) echo "20ac 0081 201a 0192 201e 2026 2020 2021 02c6 2030 0160 2039 0152 008d 008e 008f 0090 2018 2019 201c 201d 2022 2013 2014 02dc 2122 0161 203a 0153 009d 009e 0178 00a0 00a1 00a2 00a3 00a4 00a5 00a6 00a7 00a8 00a9 00aa 00ab 00ac 00ad 00ae 00af 00b0 00b1 00b2 00b3 00b4 00b5 00b6 00b7 00b8 00b9 00ba 00bb 00bc 00bd 00be 00bf 00c0 00c1 00c2 00c3 00c4 00c5 00c6 00c7 00c8 00c9 00ca 00cb 00cc 00cd 00ce 00cf 011e 00d1 00d2 00d3 00d4 00d5 00d6 00d7 00d8 00d9 00da 00db 00dc 0130 015e 00df 00e0 00e1 00e2 00e3 00e4 00e5 00e6 00e7 00e8 00e9 00ea 00eb 00ec 00ed 00ee 00ef 011f 00f1 00f2 00f3 00f4 00f5 00f6 00f7 00f8 00f9 00fa 00fb 00fc 0131 015f 00ff";;
    cp1255|windows-1255) echo "20ac 0081 201a 0192 201e 2026 2020 2021 02c6 2030 008a 2039 008c 008d 008e 008f 0090 2018 2019 201c 201d 2022 2013 2014 02dc 2122 009a 203a 009c 009d 009e 009f 00a0 00a1 00a2 00a3 20aa 00a5 00a6 00a7 00a8 00a9 00d7 00ab 00ac 00ad 00ae 00af 00b0 00b1 00b2 00b3 00b4 00b5 00b6 00b7 00b8 00b9 00f7 00bb 00bc 00bd 00be 00bf 05b0 05b1 05b2 05b3 05b4 05b5 05b6 05b7 05b8 05b9 00ca 05bb 05bc 05bd 05be 05bf 05c0 05c1 05c2 05c3 05f0 05f1 05f2 05f3 05f4 00d9 00da 00db 00dc 00dd 00de 00df 05d0 05d1 05d2 05d3 05d4 05d5 05d6 05d7 05d8 05d9 05da 05db 05dc 05dd 05de 05df 05e0 05e1 05e2 05e3 05e4 05e5 05e6 05e7 05e8 05e9 05ea 00fb 00fc 200e 200f 00ff";;
    cp1256|windows-1256) echo "20ac 067e 201a 0192 201e 2026 2020 2021 02c6 2030 0679 2039 0152 0686 0698 0688 06af 2018 2019 201c 201d 2022 2013 2014 06a9 2122 0691 203a 0153 200c 200d 06ba 00a0 060c 00a2 00a3 00a4 00a5 00a6 00a7 00a8 00a9 06be 00ab 00ac 00ad 00ae 00af 00b0 00b1 00b2 00b3 00b4 00b5 00b6 00b7 00b8 00b9 061b 00bb 00bc 00bd 00be 061f 06c1 0621 0622 0623 0624 0625 0626 0627 0628 0629 062a 062b 062c 062d 062e 062f 0630 0631 0632 0633 0634 0635 0636 00d7 0637 0638 0639 063a 0640 0641 0642 0643 00e0 0644 00e2 0645 0646 0647 0648 00e7 00e8 00e9 00ea 00eb 0649 064a 00ee 00ef 064b 064c 064d 064e 00f4 064f 0650 00f7 0651 00f9 0652 00fb 00fc 200e 200f 06d2";;
    cp1257|windows-1257) echo "20ac 0081 201a 0083 201e 2026 2020 2021 0088 2030 008a 2039 008c 00a8 02c7 00b8 0090 2018 2019 201c 201d 2022 2013 2014 0098 2122 009a 203a 009c 00af 02db 009f 00a0 00a1 00a2 00a3 00a4 00a5 00a6 00a7 00d8 00a9 0156 00ab 00ac 00ad 00ae 00c6 00b0 00b1 00b2 00b3 00b4 00b5 00b6 00b7 00f8 00b9 0157 00bb 00bc 00bd 00be 00e6 0104 012e 0100 0106 00c4 00c5 0118 0112 010c 00c9 0179 0116 0122 0136 012a 013b 0160 0143 0145 00d3 014c 00d5 00d6 00d7 0172 0141 015a 016a 00dc 017b 017d 00df 0105 012f 0101 0107 00e4 00e5 0119 0113 010d 00e9 017a 0117 0123 0137 012b 013c 0161 0144 0146 00f3 014d 00f5 00f6 00f7 0173 0142 015b 016b 00fc 017c 017e 02d9";;
    cp1258|windows-1258) echo "20ac 0081 201a 0192 201e 2026 2020 2021 02c6 2030 008a 2039 0152 008d 008e 008f 0090 2018 2019 201c 201d 2022 2013 2014 02dc 2122 009a 203a 0153 009d 009e 0178 00a0 00a1 00a2 00a3 00a4 00a5 00a6 00a7 00a8 00a9 00aa 00ab 00ac 00ad 00ae 00af 00b0 00b1 00b2 00b3 00b4 00b5 00b6 00b7 00b8 00b9 00ba 00bb 00bc 00bd 00be 00bf 00c0 00c1 00c2 0102 00c4 00c5 00c6 00c7 00c8 00c9 00ca 00cb 0300 00cd 00ce 00cf 0110 00d1 0309 00d3 00d4 01a0 00d6 00d7 00d8 00d9 00da 00db 00dc 01af 0303 00df 00e0 00e1 00e2 0103 00e4 00e5 00e6 00e7 00e8 00e9 00ea 00eb 0301 00ed 00ee 00ef 0111 00f1 0323 00f3 00f4 01a1 00f6 00f7 00f8 00f9 00fa 00fb 00fc 01b0 20ab 00ff";;
    cp874|windows-874) echo "20ac 0081 0082 0083 0084 2026 0086 0087 0088 0089 008a 008b 008c 008d 008e 008f 0090 2018 2019 201c 201d 2022 2013 2014 0098 0099 009a 009b 009c 009d 009e 009f 00a0 0e01 0e02 0e03 0e04 0e05 0e06 0e07 0e08 0e09 0e0a 0e0b 0e0c 0e0d 0e0e 0e0f 0e10 0e11 0e12 0e13 0e14 0e15 0e16 0e17 0e18 0e19 0e1a 0e1b 0e1c 0e1d 0e1e 0e1f 0e20 0e21 0e22 0e23 0e24 0e25 0e26 0e27 0e28 0e29 0e2a 0e2b 0e2c 0e2d 0e2e 0e2f 0e30 0e31 0e32 0e33 0e34 0e35 0e36 0e37 0e38 0e39 0e3a 00db 00dc 00dd 00de 0e3f 0e40 0e41 0e42 0e43 0e44 0e45 0e46 0e47 0e48 0e49 0e4a 0e4b 0e4c 0e4d 0e4e 0e4f 0e50 0e51 0e52 0e53 0e54 0e55 0e56 0e57 0e58 0e59 0e5a 0e5b 00fc 00fd 00fe 00ff";;
  esac
}
_sub_cp_run() {   # $1 in  $2 out  $3 charset -> 0 ok (pure awk)
  local tbl; tbl=$(sub_cp_table "$3"); [[ -n $tbl ]] || return 1
  LC_ALL=C awk -v tbl="$tbl" '
    function u8(cp) {
      if (cp < 128)  return sprintf("%c", cp)
      if (cp < 2048) return sprintf("%c%c", 192 + int(cp / 64), 128 + cp % 64)
      return sprintf("%c%c%c", 224 + int(cp / 4096), 128 + int(cp / 64) % 64, 128 + cp % 64)
    }
    function hex(s,  i, n) { n = 0; for (i = 1; i <= length(s); i++) n = n * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; return n }
    BEGIN { n = split(tbl, t, " "); for (i = 1; i <= n; i++) m[sprintf("%c", 127 + i)] = u8(hex(t[i])) }
    { line = $0
      if (line ~ /[\200-\377]/) { out = ""; l = length(line); for (i = 1; i <= l; i++) { c = substr(line, i, 1); out = out ((c in m) ? m[c] : c) } line = out }
      print line }
  ' "$1" > "$2" 2>/dev/null && [[ -s $2 ]]
}
SUB_AWK_OK=""
sub_awk_ok() {   # one-time self-check: some awk builds mishandle raw bytes - then we fall back to iconv instead of risking damaged text
  [[ -n $SUB_AWK_OK ]] && { [[ $SUB_AWK_OK == 1 ]]; return; }
  local d; d=$(mktemp -d 2>/dev/null) || { SUB_AWK_OK=0; return 1; }
  printf '\330\263\331\204\n' > "$d/a"; printf 'x\323\341\n' > "$d/b"; printf '\323\341\307\343\n' > "$d/c"
  if _sub_is_utf8_awk "$d/a" && ! _sub_is_utf8_awk "$d/b" && _sub_cp_run "$d/c" "$d/o" cp1256 \
     && [[ $(od -An -v -tx1 "$d/o" | tr -d ' \n') == d8b3d984d8a7d985* ]]; then SUB_AWK_OK=1; else SUB_AWK_OK=0; fi
  rm -rf -- "$d"
  [[ $SUB_AWK_OK == 1 ]]
}
sub_is_utf8() {   # $1 file -> 0 = valid UTF-8 text. Works on phones WITHOUT iconv (awk first, iconv as the backup)
  if sub_awk_ok; then _sub_is_utf8_awk "$1"; return; fi
  if sub_has_iconv; then iconv -f UTF-8 -t UTF-8 < "$1" >/dev/null 2>&1; return; fi
  return 0
}
sub_cp_to_utf8() {   # $1 in  $2 out  $3 charset -> 0 ok. Built-in single-byte code pages (Windows-1250..1258, 874): NO iconv needed
  sub_awk_ok || return 1
  _sub_cp_run "$1" "$2" "$3"
}
sub_text_utf8() {   # $1 in  $2 out (name ends .srt/.ass/.vtt)  $3 lang -> 0 = $2 is clean UTF-8 subtitle text ; 1 = unusable (SUB_ERR says why)
  # Persian / Arabic subtitles are very often saved as Windows-1256 (or UTF-16): ffmpeg then fails or stores garbage.
  local in=$1 out=$2 lang=${3:-} bom enc="" c cands want tmp
  SUB_ERR=""; SUB_NOTE=""
  [[ -s $in ]] || { SUB_ERR="the subtitle file is empty"; return 1; }
  tmp="$out.tmp$$"
  bom=$(head -c 4 -- "$in" 2>/dev/null | od -An -tx1 | tr -d ' \n')
  case $bom in
    fffe0000*|0000feff*) enc=UTF-32;;
    fffe*|feff*)         enc=UTF-16;;
  esac
  if [[ -n $enc ]]; then
    if command -v iconv >/dev/null 2>&1 && iconv -f "$enc" -t UTF-8 < "$in" > "$tmp" 2>/dev/null && [[ -s $tmp ]]; then
      SUB_NOTE="the text was $enc - converted to UTF-8"
    else
      cp -f -- "$in" "$tmp" || { SUB_ERR="cannot read the subtitle file"; return 1; }   # ffmpeg reads UTF-16 with a BOM by itself
    fi
  else
    if [[ $bom == efbbbf* ]]; then tail -c +4 -- "$in" > "$tmp"; else cp -f -- "$in" "$tmp"; fi
    [[ -s $tmp ]] || { rm -f -- "$tmp"; SUB_ERR="cannot read the subtitle file"; return 1; }
    if ! sub_is_utf8 "$tmp"; then
      case ${lang,,} in
        fa|ar|ur|ku|ps|sd|ug|prs) cands="cp1256";;
        tr|az)                   cands="cp1254";;
        ru|uk|bg|be|sr|mk|kk|ky|tg|mn) cands="cp1251";;
        el)                      cands="cp1253";;
        he|yi)                   cands="cp1255";;
        pl|cs|sk|hu|ro|hr|sl|sq|bs) cands="cp1250";;
        lt|lv|et)                cands="cp1257";;
        th) cands="cp874";;   vi) cands="cp1258";;   zh) cands="GB18030 BIG5";;   ja) cands="CP932 EUC-JP";;   ko) cands="CP949";;
        *)                       cands="cp1252";;
      esac
      [[ -n ${SUB_CHARSET:-} ]] && cands=$SUB_CHARSET
      enc=""
      for c in $cands; do
        if sub_cp_to_utf8 "$tmp" "$tmp.c" "$c"; then enc=$c; break; fi       # built-in code pages: works without iconv
        if sub_has_iconv && iconv -f "$c" -t UTF-8 < "$tmp" > "$tmp.c" 2>/dev/null && [[ -s $tmp.c ]]; then enc=$c; break; fi
        if [[ ${out##*.} == srt ]]; then                                       # last resort: ffmpeg's own converter
          cp -f -- "$tmp" "$tmp.in.srt"
          if ffmpeg -nostdin -v error -y -sub_charenc "$c" -i "$tmp.in.srt" -f srt "$tmp.c" 2>/dev/null && [[ -s $tmp.c ]]; then enc=$c; fi
          rm -f -- "$tmp.in.srt"
          [[ -n $enc ]] && break
        fi
      done
      if [[ -n $enc ]]; then mv -f -- "$tmp.c" "$tmp"; fi
      rm -f -- "$tmp.c"
      if [[ -z $enc ]]; then
        rm -f -- "$tmp"
        SUB_ERR="the text is not UTF-8 and could not be converted (multi-byte encodings need iconv: pkg install libiconv; or set SUB_CHARSET=CP1256)"; return 1
      fi
      SUB_NOTE="the text was ${enc^^} - converted to UTF-8"
      if [[ ${lang,,} == fa && ${enc,,} == cp1256 ]]; then      # legacy files use the ARABIC yeh / kaf; Persian needs ی / ک
        LC_ALL=C sed -e "s/$(printf '\xd9\x8a')/$(printf '\xdb\x8c')/g" -e "s/$(printf '\xd9\x83')/$(printf '\xda\xa9')/g" "$tmp" > "$tmp.c" \
          && [[ -s $tmp.c ]] && mv -f -- "$tmp.c" "$tmp"
        rm -f -- "$tmp.c"; SUB_NOTE+=" (Arabic yeh/kaf -> Persian ی/ک)"
      fi
    fi
  fi
  mv -f -- "$tmp" "$out" || { rm -f -- "$tmp"; SUB_ERR="cannot write the temporary subtitle file"; return 1; }
  case ${out##*.} in ass|ssa) want='Dialogue:';; *) want='-->';; esac
  grep -aq -- "$want" "$out" || { SUB_ERR="no subtitle lines found (is it really a text subtitle file)"; return 1; }
  return 0
}
sub_stage_text() {   # $1 in  $2 out  $3 lang -> $2 = UTF-8 copy of the subtitle file; falls back to a plain copy (never fails the caller)
  if sub_text_utf8 "$1" "$2" "${3:-}"; then [[ -n $SUB_NOTE ]] && info "  Subtitle file: $SUB_NOTE."; return 0; fi
  cp -f -- "$1" "$2"
}
sub_inspect() {   # $1 video -> SI_* in ONE ffprobe call (replaces three): counts, per-stream codecs, duration
  local line kv k v P=() ctype codec ch dur tdur dflt
  SI_NV=0; SI_NA=0; SI_NS=0; SI_NT=0; SI_ACODEC=(); SI_ACH=(); SI_SCODEC=(); SI_SDEF=0; SI_DUR=""; SI_VDUR=""
  [[ -f $1 ]] || { err "Not a file: $1"; return 1; }
  while IFS= read -r line; do
    ctype=""; codec=""; ch=0; dur=""; tdur=""; dflt=0
    IFS='|' read -ra P <<<"$line"
    for kv in "${P[@]:1}"; do
      k=${kv%%=*}; v=${kv#*=}
      case $k in
        codec_type) ctype=$v;;  codec_name) codec=$v;;  channels) [[ $v =~ ^[0-9]+$ ]] && ch=$v;;
        duration) dur=$v;;  tag:DURATION) tdur=$v;;  disposition:default) [[ $v == 1 ]] && dflt=1;;
      esac
    done
    case ${P[0]} in
      format) SI_DUR=$dur;;
      stream)
        case $ctype in
          video)      SI_NV=$(( SI_NV + 1 )); if [[ -z $SI_VDUR ]]; then SI_VDUR=$dur; [[ $SI_VDUR =~ ^[0-9.]+$ ]] || SI_VDUR=$tdur; fi;;
          audio)      SI_NA=$(( SI_NA + 1 )); SI_ACODEC+=("$codec"); SI_ACH+=("$ch");;
          subtitle)   SI_NS=$(( SI_NS + 1 )); SI_SCODEC+=("$codec"); (( dflt )) && SI_SDEF=1;;
          attachment) SI_NT=$(( SI_NT + 1 ));;
        esac;;
    esac
  done < <(ffprobe -v error -show_entries \
    'format=duration:stream=codec_type,codec_name,channels,duration:stream_tags=DURATION:stream_disposition=default' \
    -of compact -- "$1" 2>/dev/null)
  (( SI_NV > 0 )) || { err "No video stream: $(basename -- "$1")"; return 1; }
  if ! [[ $SI_DUR =~ ^[0-9]+(\.[0-9]+)?$ ]]; then          # container has no duration (live capture, cut file): not fatal for a stream copy
    if [[ $SI_VDUR =~ ^[0-9]+(\.[0-9]+)?$ ]]; then SI_DUR=$SI_VDUR
    elif [[ $SI_VDUR =~ ^[0-9]+:[0-9]+:[0-9.]+$ ]]; then SI_DUR=$(awk -F: -v t="$SI_VDUR" 'BEGIN{ split(t, a, ":"); printf "%.3f", a[1]*3600 + a[2]*60 + a[3] }')
    else SI_DUR=0; fi
  fi
  return 0
}
mkv_sub_copy_args() {   # needs SI_SCODEC -> MKV_SC: copy every existing subtitle track AS IT IS (ASS style, PGS / VobSub bitmaps);
  local i                # only tracks Matroska cannot hold (MP4 mov_text, old text formats) are turned into SRT
  MKV_SC=(-c:s copy)
  for i in "${!SI_SCODEC[@]}"; do
    case ${SI_SCODEC[i]} in
      mov_text|text|microdvd|sami|realtext|jacosub|subviewer1|subviewer|vplayer|pjs|mpl2|stl) MKV_SC+=("-c:s:$i" srt);;
    esac
  done
}

# =========================================================== SUBTITLE STUDIO
sub_embed_soft() {   # $1 video -> add a text subtitle file as a NEW selectable track; picture and audio are never re-encoded (MKV: nothing is lost)
  local rc
  TMPD=$(mktemp -d) || { err "Cannot create temp dir."; return 1; }
  sub_embed_core "$1"; rc=$?
  rm -rf -- "$TMPD"; TMPD=""
  return $rc
}
sub_embed_core() {
  local vid srt sub_in sext lang ext newc out base tmp rc i k kept=0 dropped=0 nre=0 subidx sz need free ab dflt n_out odur c
  local -a fmt vmap amap smap tmap acod scod meta disp
  vid=$(readlink -f -- "$1") || return 1
  [[ -f $vid ]] || { err "Not a file: $1"; return 1; }
  resolve_srt "$vid" || { warn "Cancelled."; return 1; }
  sub_in=$SRT_OUT
  lang=$(ask "Language code (fa, en, ar, ...)" "$SUB_LANG")
  c=$(sub_lang_norm "$lang")
  [[ $c == und ]] && [[ -n $lang && ${lang,,} != und ]] && warn "\"$lang\" is not a language code I know - the track is tagged \"und\" (fa, en, ar, tr, ...)."
  lang=$(lang3 "$c")
  ext="mp4"
  case ${vid##*.} in [mM][kK][vV]|[mM][kK]3[dD]) ext="mkv";; esac
  sext=${sub_in##*.}; sext=${sext,,}
  case $sext in srt|ass|ssa|vtt) ;; *) sext=srt;; esac
  srt="$TMPD/sub.$sext"
  if ! sub_text_utf8 "$sub_in" "$srt" "$c"; then err "$(basename -- "$sub_in"): $SUB_ERR"; return 1; fi
  [[ -n $SUB_NOTE ]] && info "  Subtitle file: $SUB_NOTE."
  if [[ $ext == mkv ]]; then
    case $sext in ass|ssa) newc=ass;; vtt) newc=webvtt;; *) newc=srt;; esac
  else newc=mov_text; fi
  sub_inspect "$vid" || return 1
  DUR=$SI_DUR; EDUR=$DUR

  # ---- what goes into the new file
  amap=(-map '0:a?'); tmap=(); smap=(); scod=(); acod=(-c:a copy)
  if [[ $ext == mkv ]]; then
    vmap=(-map 0:v)                                   # every video stream
    (( SI_NS > 0 )) && smap=(-map '0:s?')             # every existing subtitle track, bitmap ones too (PGS / VobSub fit into MKV)
    kept=$SI_NS
    (( SI_NT > 0 )) && tmap=(-map '0:t?')             # attached fonts (styled ASS needs them) and covers
    mkv_sub_copy_args; scod=("${MKV_SC[@]}")
  else
    vmap=(-map 0:v:0)
    for i in "${!SI_SCODEC[@]}"; do
      case ${SI_SCODEC[i]} in
        subrip|srt|ass|ssa|mov_text|webvtt|text|stl) smap+=(-map "0:s:$i"); kept=$(( kept + 1 ));;
        *) dropped=$(( dropped + 1 ));;
      esac
    done
    (( dropped )) && warn "$dropped bitmap subtitle track(s) (PGS / VobSub) cannot go into MP4 and are left out - an MKV keeps them."
    scod=(-c:s mov_text)
  fi
  if (( SI_NA == 0 )); then amap=(); acod=(-an)
  elif [[ $ext == mp4 ]]; then      # MP4 holds only some audio codecs: judge EVERY track, not just the first
    for (( i = 0; i < SI_NA; i++ )); do
      case ${SI_ACODEC[i]} in
        aac|mp3|ac3|eac3) ;;
        *) ab=128; (( SI_ACH[i] > 2 )) && ab=$(( 64 * SI_ACH[i] ))
           acod+=("-c:a:$i" aac "-b:a:$i" "${ab}k"); nre=$(( nre + 1 ));;
      esac
    done
  fi
  subidx=$kept
  meta=(-metadata:s:s:$subidx language="$lang")
  disp=()
  dflt=y
  (( SI_NS > 0 )) && ! yesno "Make the new track the default one (shown automatically)?" y && dflt=n
  if [[ $dflt == y ]]; then
    for (( i = 0; i < kept; i++ )); do disp+=("-disposition:s:$i" -default); done
    disp+=("-disposition:s:$subidx" +default)
  fi

  # ---- output name, free space, temp file
  base=$(basename -- "$vid"); base=${base%.*}
  out=$(unique_file "$(dirname -- "$vid")" "${base}_subbed" "$ext")
  sz=$(fsize "$vid"); need=$(( sz + sz / 50 + 33554432 ))
  free=$(free_bytes "$(dirname -- "$vid")")
  if (( free > 0 && free < need )); then
    err "Not enough free space for the new file: need about $(human "$need"), only $(human "$free") free in $(pretty "$(dirname -- "$vid")")."
    return 1
  fi
  mkdir -p "$CONF_DIR" 2>/dev/null
  if [[ $ext == mp4 ]]; then
    out_tmp "$out" "$sz"; tmp=$OT_TMP
    fmt=(-f mp4); (( OT_DIRECT )) || fmt+=(-movflags +faststart)
  else
    tmp="$out.part"; OT_DIRECT=0
    fmt=(-f matroska)
  fi
  CUR_TMP=$tmp
  run_ffmpeg "subs" 1 1 -i "$vid" -i "$srt" "${vmap[@]}" "${amap[@]}" "${smap[@]}" "${tmap[@]}" -map 1:0 \
    -c:v copy "${acod[@]}" "${scod[@]}" "-c:s:$subidx" "$newc" "${meta[@]}" "${disp[@]}" \
    "${fmt[@]}" -max_muxing_queue_size 2048 "$tmp"
  rc=$?; CUR_TMP=""

  # ---- check the result BEFORE it replaces anything
  if (( rc == 0 )) && [[ -s $tmp ]]; then
    n_out=$(count_subs "$tmp")
    odur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 -- "$tmp" 2>/dev/null)
    if (( n_out != kept + 1 )); then
      err "Check failed: the new file has $n_out subtitle track(s), expected $(( kept + 1 ))."; rc=1
    elif [[ $odur =~ ^[0-9]+(\.[0-9]+)?$ ]] && awk -v a="$odur" -v b="${DUR:-0}" 'BEGIN{ exit !(b > 5 && a < b - 3 && a < b * 0.99) }'; then
      err "Check failed: the new file is shorter ($odur s) than the original ($DUR s)."; rc=1
    fi
  fi
  if (( rc == 0 )) && [[ -s $tmp ]] && commit_out "$tmp" "$out"; then
    ok "Subtitled file: $(pretty "$out")"
    local anote="copied" nt=0; (( nre )) && anote="$nre re-encoded to AAC for MP4"; [[ $ext == mkv ]] && nt=$SI_NT
    info "  + new track: $lang ($newc)   kept: $SI_NA audio ($anote), $kept subtitle track(s), $nt attachment(s)"
    command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
    yesno "Open it now?" n && open_file "$out"
    return 0
  fi
  rm -f -- "$tmp" 2>/dev/null
  err "Embedding failed."
  tail -n 5 "$LOG" >&2
  return 1
}

sub_burn() {   # $1 video -> burn SRT permanently into the picture (re-encode)
  local vid=$(readlink -f -- "$1") srt style mode sz col out base venc aenc tmp rc
  local -a bfast=()
  resolve_srt "$vid" || { warn "Cancelled."; return 1; }
  srt=$SRT_OUT
  echo " 1) Small white    2) Medium white (default)   3) Medium yellow   4) Large white"
  style=$(ask "Style" "2")
  case $style in
    1) sz=18; col="&H00FFFFFF";;
    3) sz=24; col="&H0000FFFF";;
    4) sz=32; col="&H00FFFFFF";;
    *) sz=24; col="&H00FFFFFF";;
  esac
  echo " 1) Fast (H.264 veryfast - quickest)"
  echo " 2) High quality (H.265 - recommended)"
  mode=$(ask "Encode mode" "2")
  probe "$vid" || return 1
  EDUR=$DUR
  aenc=(-c:a copy)
  case $SRC_ACODEC in ""|none) aenc=(-an);; aac|mp3|ac3|eac3) ;; *) aenc=(-c:a aac -b:a 128k);; esac
  base=$(basename -- "$vid"); base=${base%.*}
  out=$(unique_file "$(dirname -- "$vid")" "${base}_burned" "mp4")
  out_tmp "$out" "$(fsize "$vid")"; tmp=$OT_TMP; CUR_TMP=$tmp
  bfast=(-movflags +faststart); (( OT_DIRECT )) && bfast=()
  if [[ $mode == 1 ]]; then
    venc=(-c:v libx264 -preset veryfast -crf 21 -pix_fmt yuv420p)
  else
    venc=(-c:v libx265 -preset fast -crf 20 -tag:v hvc1 -pix_fmt yuv420p -x265-params log-level=error)
  fi
  TMPD=$(mktemp -d) || return 1
  sub_stage_text "$srt" "$TMPD/sub.srt" "$SUB_LANG"
  mkdir -p "$CONF_DIR" 2>/dev/null
  info "Burning subtitles (this re-encodes the video)..."
  ( cd "$TMPD" && run_ffmpeg "burn" 1 1 -i "$vid" -map 0:v:0 -map '0:a?' \
      -vf "$(make_sub_filter "$sz" "$col")" "${venc[@]}" "${aenc[@]}" "${bfast[@]}" -f mp4 "$tmp" )
  rc=$?
  rm -rf "$TMPD"; TMPD=""
  CUR_TMP=""
  if (( rc == 0 )) && [[ -s $tmp ]] && commit_out "$tmp" "$out"; then
    ok "Burned file: $(pretty "$out")"
    command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
    yesno "Open it now?" n && open_file "$out"
    return 0
  fi
  rm -f -- "$tmp" 2>/dev/null
  err "Burn failed."
  tail -n 5 "$LOG" >&2
  return 1
}

sub_extract() {   # $1 video -> dump subtitle streams to .srt files
  local vid=$(readlink -f -- "$1") subs=() i c codec lang base dir out k sel=() suffix
  mapfile -t subs < <(ffprobe -v error -select_streams s -show_entries stream=codec_name:stream_tags=language -of csv=p=0 -- "$vid" 2>/dev/null)
  (( ${#subs[@]} == 0 )) && { warn "No subtitle streams in this file."; return 1; }
  echo "  Subtitle streams:"
  for i in "${!subs[@]}"; do
    IFS=, read -r codec lang <<<"${subs[i]}"
    printf ' %2d) %-12s lang: %s\n' $(( i + 1 )) "${codec:-?}" "${lang:--}"
  done
  c=$(ask "Number (a = extract all)" "1")
  base=$(basename -- "$vid"); base=${base%.*}
  dir=$(dirname -- "$vid")
  if [[ ${c,,} == a ]]; then sel=("${!subs[@]}")
  elif [[ $c =~ ^[0-9]+$ ]] && (( c >= 1 && c <= ${#subs[@]} )); then sel=( $(( c - 1 )) )
  else return 1; fi
  mkdir -p "$CONF_DIR" 2>/dev/null
  for k in "${sel[@]}"; do
    IFS=, read -r codec lang <<<"${subs[k]}"
    suffix=${lang//[^A-Za-z0-9_-]/}; suffix=${suffix:0:16}; suffix=${suffix:-track$(( k + 1 ))}      # the tag comes from the video file
    out=$(unique_file "$dir" "${base}_${suffix}" "srt")
    if ffmpeg -nostdin -hide_banner -loglevel error -y -i "$vid" -map "0:s:$k" -c:s srt "$out" 2>>"$LOG"; then
      ok "Extracted: $(pretty "$out")"
    else
      err "Failed to extract stream $(( k + 1 ))."
    fi
  done
}

sub_remove() {   # $1 video -> drop all subtitle tracks (instant, no re-encode)
  local vid=$(readlink -f -- "$1") ext fmt out rc base tmp
  (( $(count_subs "$vid") > 0 )) || { warn "No subtitle streams in this file."; return 1; }
  ext="mp4"
  case ${vid##*.} in mkv|MKV) ext="mkv";; esac
  probe "$vid" || return 1
  EDUR=$DUR
  base=$(basename -- "$vid"); base=${base%.*}
  out=$(unique_file "$(dirname -- "$vid")" "${base}_nosub" "$ext")
  mkdir -p "$CONF_DIR" 2>/dev/null
  if [[ $ext == mp4 ]]; then
    out_tmp "$out" "$(fsize "$vid")"; tmp=$OT_TMP
    fmt=(-f mp4); (( OT_DIRECT )) || fmt+=(-movflags +faststart)
  else
    tmp="$out.part"; OT_DIRECT=0; fmt=(-f matroska)
  fi
  CUR_TMP=$tmp
  run_ffmpeg "subs" 1 1 -i "$vid" -map 0:v:0 -map '0:a?' -map '-0:s' -c:v copy -c:a copy "${fmt[@]}" "$tmp"
  rc=$?; CUR_TMP=""
  if (( rc == 0 )) && [[ -s $tmp ]] && commit_out "$tmp" "$out"; then
    ok "Clean file: $(pretty "$out")"
    command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
    yesno "Open it now?" n && open_file "$out"
    return 0
  fi
  rm -f -- "$tmp" 2>/dev/null
  err "Removing subtitles failed."
  tail -n 5 "$LOG" >&2
  return 1
}

sub_list() {   # $1 video -> show subtitle streams
  local vid=$(readlink -f -- "$1") i=0 codec lang
  while IFS=, read -r codec lang; do
    i=$(( i + 1 ))
    printf '  %d) %-12s lang: %s\n' "$i" "${codec:-?}" "${lang:--}"
  done < <(ffprobe -v error -select_streams s -show_entries stream=codec_name:stream_tags=language -of csv=p=0 -- "$vid" 2>/dev/null)
  (( i == 0 )) && warn "No subtitle streams."
  return 0
}

sub_studio() {
  local vid="" c
  while true; do
    clear_screen
    ui_title "Subtitle Studio"
    if [[ -n $vid ]]; then printf ' Target: %s\n\n' "$(trunc "$(pretty "$vid")")"
    else printf ' Target: (none selected)\n\n'; fi
    echo " 1) Select target video"
    echo " 2) Embed SRT (soft subtitle - selectable, instant)"
    echo " 3) Burn SRT into video (permanent, re-encodes)"
    echo " 4) Extract subtitles to .srt files"
    echo " 5) Remove subtitle tracks (instant)"
    echo " 6) List subtitle streams"
    echo " b) back"
    read -r -p "> " c || return
    case $c in
      1) if pick_target; then vid=$PICK_RESULT; ok "Target: $(basename -- "$vid")"; fi;;
      2) [[ -n $vid ]] && sub_embed_soft "$vid"; pause;;
      3) [[ -n $vid ]] && sub_burn "$vid"; pause;;
      4) [[ -n $vid ]] && sub_extract "$vid"; pause;;
      5) [[ -n $vid ]] && sub_remove "$vid"; pause;;
      6) [[ -n $vid ]] && sub_list "$vid"; pause;;
      b|B|"") return;;
    esac
  done
}

# ================================================== REPAIR & SYNC (v2.1)
# For videos that play fine in VLC/MX Player but drift out of sync (or refuse
# to play) on TVs and USB players. Typical causes: variable frame rate, odd
# audio sample rates, TV-unsafe codecs, broken start timestamps, no faststart.

extract_subs_silent() {   # $1 video  $2 output path without extension
  local vid=$1 obase=$2 i=0 n=0 codec lang out skipped
  while IFS=, read -r codec lang; do
    i=$(( i + 1 ))
    case $codec in
      subrip|srt|ass|ssa|mov_text|webvtt|text|stl) ;;
      *) continue;;
    esac
    if (( n == 0 )); then out="$obase.srt"; else out="${obase}.${i}.srt"; fi
    if ffmpeg -nostdin -hide_banner -loglevel error -y -i "$vid" -map "0:s:$(( i - 1 ))" \
        -c:s srt "$out" 2>>"$LOG"; then
      n=$(( n + 1 )); ok "Subtitle extracted: $(basename -- "$out")${lang:+ ($lang)}"
    fi
  done < <(ffprobe -v error -select_streams s -show_entries stream=codec_name:stream_tags=language \
           -of csv=p=0 -- "$vid" 2>/dev/null)
  skipped=$(( $(count_subs "$vid") - n ))
  (( skipped > 0 )) && warn "$skipped bitmap subtitle track(s) cannot become .srt - skipped."
  (( n > 0 )) && info "Tip: keep the .srt next to the video - most TV players auto-load it."
  return 0
}


# ----------------------------------------------- repair helpers (v2.6) ------
keep_dates() { touch -r "$1" "$2" 2>/dev/null; return 0; }   # output keeps the original file time (gallery order)
space_check() {   # $1 destination dir  $2 bytes needed -> 0 = enough room (checked BEFORE a long job)
  local free
  free=$(free_bytes "$1")
  if [[ $free =~ ^[0-9]+$ ]] && (( free > 0 && free < $2 )); then
    err "Not enough free space in $(pretty "$1"): need about $(human "$2"), only $(human "$free") free."
    return 1
  fi
  return 0
}
repair_verify() { spin_start "checking the result"; repair_verify_run "$@"; local rc=$?; spin_stop; return $rc; }
repair_verify_run() {   # $1 output  $2 expected duration  $3 slack seconds  (needs diag_probe of the OUTPUT just done)
  local out=$1 exp=$2 slack=${3:-0} dd gap te
  local -a issues=()
  VERIFY_OK=1; VERIFY_NOTE=""
  dd=$(awk -v a="$D_DUR" -v b="$exp" 'BEGIN{ d = a - b; if (d < 0) d = -d; printf "%.2f", d }')
  if awk -v d="$dd" -v s="$slack" 'BEGIN{ exit !(d > 1.0 + s) }'; then issues+=("length differs from the original by ${dd}s"); fi
  if (( D_ANUM > 0 )) && [[ -n $D_VDUR && -n $D_ADUR ]]; then
    gap=$(awk -v a="$D_ADUR" -v v="$D_VDUR" 'BEGIN{ d = a - v; if (d < 0) d = -d; printf "%.2f", d }')
    if awk -v d="$gap" -v s="$slack" 'BEGIN{ exit !(d > 0.6 + s) }'; then issues+=("audio and video lengths differ by ${gap}s"); fi
  fi
  te=$(ffmpeg -nostdin -v error -sseof -4 -i "$out" -map 0:v:0 -an -f null - 2>&1 | head -n 2)
  [[ -n $te ]] && issues+=("the last seconds do not decode cleanly")
  if (( ${#issues[@]} )); then VERIFY_OK=0; VERIFY_NOTE=$(IFS=';'; printf '%s' "${issues[*]}"); fi
  return 0
}

repair_rescue_run() {   # called from repair_file: re-encode video + audio cleanly, skipping damaged data
  local -a rargs=()
  rargs=(-err_detect ignore_err -fflags +genpts+discardcorrupt+igndts -analyzeduration 200M -probesize 200M -i "$src" -map 0:v:0)
  (( has_audio > 0 )) && rargs+=(-map 0:a:0)
  rargs+=(-vf "$rvf" -c:v libx264 -preset "$REPAIR_PRESET" -crf "$REPAIR_CRF" -pix_fmt yuv420p -profile:v high)
  (( THREADS_PER_JOB > 0 )) && rargs+=(-threads "$THREADS_PER_JOB")
  (( has_audio > 0 )) && rargs+=(-af "aresample=48000:async=1" -c:a aac -b:a "${abr}k")
  rargs+=(-sn -map_metadata -1 -map_chapters -1 "${meta[@]}" -muxdelay 0 -avoid_negative_ts make_zero \
    "${fast[@]}" -max_muxing_queue_size 4096 -f mp4 "$tmp")
  run_ffmpeg "rescue" 1 1 "${rargs[@]}"
}

# ============================================================ REPAIR LAB (v3.1)
repair_mp4box() {   # $1 src $2 outdir -> RM_OUT ; MP4Box rewrites the container (rebuilds index tables)
  local src=$1 od=$2 base out
  RM_OUT=""
  tool_have MP4Box || return 1
  base=${src##*/}; base=${base%.*}
  mkdir -p -- "$od"; out=$(unique_file "$od" "${base}_mp4box" mp4)
  MP4Box -add "$src" -new "$out" >>"${LOGF:-$LOG}" 2>&1
  [[ -s $out ]] || { rm -f -- "$out"; return 1; }
  RM_OUT=$out
}
repair_untrunc() {   # $1 broken $2 healthy reference (same camera/settings) $3 outdir -> RM_OUT
  local src=$1 ref=$2 od=$3 base made out
  RM_OUT=""
  tool_have untrunc || return 1
  [[ -f $ref ]] || return 1
  base=${src##*/}; made="${src%.*}_fixed.${src##*.}"
  mkdir -p -- "$od"
  rm -f -- "$made"
  ( cd "$(dirname -- "$src")" && untrunc "$ref" "$src" >>"${LOGF:-$LOG}" 2>&1 )
  [[ -s $made ]] || return 1
  out=$(unique_file "$od" "${base%.*}_untrunc" "${src##*.}")
  mv -f -- "$made" "$out"
  RM_OUT=$out
}
repair_structural() {   # $1 src $2 tag -> 0 when the file was rebuilt from its structure (results already recorded)
  local src=$1 tag=${2:-} ext=${1##*.} od out in_sz name rd
  ext=${ext,,}
  case $ext in mp4|m4v|mov|qt|3gp|3g2) ;; *) return 1;; esac
  tool_have MP4Box || tool_have untrunc || return 1
  od=${REPAIR_OUTDIR:-$(dirname -- "$src")}; name=${src##*/}; in_sz=$(fsize "$src")
  info "${tag}Cannot read it normally - trying the structure tools ..."
  rd=$REPAIR_REF
  if tool_have MP4Box && repair_mp4box "$src" "$od"; then out=$RM_OUT
    if diag_probe "$out"; then repair_verify "$out" "$D_DUR"; else VERIFY_OK=0; fi
    if (( VERIFY_OK )); then
      keep_dates "$src" "$out"; LAST_OUT=$out
      ok "${tag}Rebuilt with MP4Box: $(basename -- "$out")  ($(human "$in_sz") -> $(human "$(fsize "$out")"))"
      add_result "$name" "$(human "$in_sz")" "$(human "$(fsize "$out")")" "-" "-" "REPAIRED (structure)" "$src" "$out"
      tally ok "$in_sz" "$(fsize "$out")"; return 0
    fi
    rm -f -- "$out"
  fi
  if tool_have untrunc; then
    if [[ -z $rd && $REPAIR_AUTO == 0 ]] && is_tty; then rd=$(ask "A healthy video from the SAME camera/app (blank = skip untrunc)" ""); rd=${rd/#\~/$HOME}; fi
    if [[ -n $rd && -f $rd ]] && repair_untrunc "$src" "$rd" "$od"; then out=$RM_OUT
      if diag_probe "$out"; then repair_verify "$out" "$D_DUR"; else VERIFY_OK=0; fi
      if (( VERIFY_OK )); then
        keep_dates "$src" "$out"; LAST_OUT=$out
        ok "${tag}Rebuilt with untrunc: $(basename -- "$out")  ($(human "$in_sz") -> $(human "$(fsize "$out")"))"
        add_result "$name" "$(human "$in_sz")" "$(human "$(fsize "$out")")" "-" "-" "REPAIRED (untrunc)" "$src" "$out"
        tally ok "$in_sz" "$(fsize "$out")"; return 0
      fi
      rm -f -- "$out"
    fi
  fi
  return 1
}
repair_lab_methods() {   # $1 src $2 ref $3 readable(1|0) -> LAB_M (names)
  LAB_M=()
  local ext=${1##*.}; ext=${ext,,}
  if (( $3 )); then LAB_M+=(quick auto rebuild rescue); fi
  case $ext in mp4|m4v|mov|qt|3gp|3g2)
    tool_have MP4Box && LAB_M+=(mp4box)
    [[ -n $2 && -f $2 ]] && tool_have untrunc && LAB_M+=(untrunc);;
  esac
}
repair_lab_label() { case $1 in
  quick) echo "quick remux";; auto) echo "smart Auto-Repair";; rebuild) echo "full rebuild";; rescue) echo "rescue mode";;
  mp4box) echo "MP4Box";; untrunc) echo "untrunc";; *) echo "$1";; esac; }
repair_lab() {   # $1 video  $2 optional healthy reference file
  local src=$(readlink -f -- "$1") ref=${2:-$REPAIR_REF} td m i readable=1 t0 t1 us out vok note np sz rows=0 win=-1 best_t=0 best_np=999 mt kept lbl exp full_src
  local -a LAB_M=() r_out=() r_us=() r_sz=() r_np=() r_ok=() r_note=() r_ran=()
  [[ -f $src ]] || { err "No such file: $1"; return 1; }
  [[ -n $ref ]] && ref=$(readlink -f -- "$ref" 2>/dev/null)
  full_src=$src
  diag_probe "$src" || readable=0
  repair_lab_methods "$src" "$ref" "$readable"
  printf '\n%s== Repair lab ==%s\n' "$C_B" "$C_0"
  printf '  %s\n' "$(trunc "$(basename -- "$src")")"
  if (( readable )); then
    info "Readable: $D_VCODEC${D_ACODEC:+ + $D_ACODEC}, $(fmt_time "$D_DUR"), $(human "$(fsize "$src")")"
    if (( LAB_SAMPLE )) || { (( ${D_DUR%%.*} > 300 )) && is_tty && yesno "This video is long (every re-encode method takes about as long as the video). Test on a 60 s sample first?" y; }; then
      LAB_SAMPLE=1
    fi
  else
    warn "ffmpeg cannot read this file (damaged headers) - only the structure tools can help."
    (( ${#LAB_M[@]} )) || { err "No structure tool available. Install MP4Box:  vc --setup repair"; return 1; }
  fi
  td=$(mktemp -d) || return 1
  if (( readable && LAB_SAMPLE )); then      # same problems, a fraction of the time: cut a 60 s piece from the middle
    mt=$(awk -v d="$D_DUR" 'BEGIN{ s = (d - 60) / 2; if (s < 0) s = 0; printf "%.2f", s }')
    ffmpeg -nostdin -v error -y -ss "$mt" -t 60 -i "$src" -c copy -map 0 -f mp4 "$td/sample.mp4" 2>>"$LOG" && [[ -s $td/sample.mp4 ]] && src="$td/sample.mp4" && info "Testing on a 60 s sample (from ${mt}s)."
  fi
  exp=$D_DUR; (( readable )) && { diag_probe "$src" && exp=$D_DUR; }
  info "Methods: $(for m in "${LAB_M[@]}"; do printf '%s, ' "$(repair_lab_label "$m")"; done | sed 's/, $//')"
  mkdir -p "$CONF_DIR"; : > "$LOG"
  for i in "${!LAB_M[@]}"; do
    m=${LAB_M[i]}
    spin_start "$(repair_lab_label "$m")"; spin_set $(( i * 100 / ${#LAB_M[@]} )) "method $(( i + 1 ))/${#LAB_M[@]}"
    now_us; t0=$NOW_US
    mkdir -p "$td/$m"
    case $m in
      mp4box)  ( LOGF="$td/$m.log"; repair_mp4box "$src" "$td/$m" ) >/dev/null 2>&1;;
      untrunc) ( LOGF="$td/$m.log"; repair_untrunc "$src" "$ref" "$td/$m" ) >/dev/null 2>&1;;
      *)       ( export SIMPLE=1 REPAIR_AUTO=1 REPAIR_OUTDIR="$td/$m" LOGF="$td/$m.log"
                 case $m in rebuild) REPAIR_FORCE=rebuild;; rescue) REPAIR_FORCE=rescue;; *) REPAIR_FORCE="";; esac
                 RESULT_FILE="$td/$m.results" STATS="$td/$m.stats"
                 case $m in quick) quickfix_file "$src";; *) repair_file "$src";; esac ) >/dev/null 2>&1;;
    esac
    now_us; us=$(( NOW_US - t0 ))
    out=$(ls -t "$td/$m"/*.mp4 "$td/$m"/*.mov 2>/dev/null | head -n1)
    r_ran[i]=1; r_us[i]=$us; r_out[i]=$out; r_ok[i]=0; r_np[i]=-1; r_sz[i]=0; r_note[i]=""
    if [[ -n $out && -s $out ]]; then
      r_sz[i]=$(fsize "$out")
      if diag_probe "$out"; then
        repair_verify "$out" "$( (( readable )) && echo "$exp" || echo "$D_DUR" )"; r_ok[i]=$VERIFY_OK; r_note[i]=$VERIFY_NOTE
        diag_report "$out" >/dev/null 2>&1; r_np[i]=$DIAG_NPROBS
      else r_note[i]="result cannot be read"; fi
    else r_note[i]="nothing produced"; fi
    spin_stop
    printf '\r\033[K'
    if [[ -n $out && -s $out ]]; then
      np=${r_np[i]}
      printf '  %-18s %7s  %9s  %s  %s\n' "$(repair_lab_label "$m")" "$(fmt_time $(( us / 1000000 )))" "$(human "${r_sz[i]}")" \
        "$( (( np == 0 )) && echo "no problems left" || { (( np > 0 )) && echo "$np problem(s) left" || echo "?"; } )" \
        "$( (( r_ok[i] )) && echo "${C_G}plays OK${C_0}" || echo "${C_R}CHECK: ${r_note[i]}${C_0}" )"
    else
      printf '  %-18s %7s  %9s  %s\n' "$(repair_lab_label "$m")" "$(fmt_time $(( us / 1000000 )))" "-" "${C_D}${r_note[i]}${C_0}"
    fi
  done
  # winner: plays OK AND no problems left, fastest; else plays OK with the fewest problems, fastest
  for i in "${!LAB_M[@]}"; do
    (( r_ok[i] )) || continue
    np=${r_np[i]}; (( np < 0 )) && continue
    if (( win < 0 )) || (( np < best_np )) || (( np == best_np && r_us[i] < best_t )); then win=$i; best_np=$np; best_t=${r_us[i]}; fi
  done
  if (( win < 0 )); then
    printf '\n  %sNo method produced a file that plays cleanly.%s\n' "$C_R" "$C_0"
    info "  Try again with a healthy reference video from the same camera (--ref FILE, needs untrunc), or keep the original."
    rm -rf -- "$td"; return 1
  fi
  m=${LAB_M[win]}
  printf '\n  %sBest:%s %s  (%s, %s)\n' "$C_G" "$C_0" "$(repair_lab_label "$m")" "$(fmt_time $(( best_t / 1000000 )))" \
    "$( (( best_np == 0 )) && echo "completely fixed" || echo "$best_np problem(s) remain" )"
  if (( LAB_SAMPLE )); then
    info "  That was on a 60 s sample. Run the winner on the whole video?"
    if is_tty && yesno "Repair the whole video with '$(repair_lab_label "$m")' now?" y; then
      rm -rf -- "$td"
      mkdir -p "$CONF_DIR"
      case $m in
        quick)   REPAIR_AUTO=1 quickfix_file "$full_src";;
        auto)    REPAIR_AUTO=1 repair_file "$full_src";;
        rebuild) REPAIR_AUTO=1 REPAIR_FORCE=rebuild repair_file "$full_src";;
        rescue)  REPAIR_AUTO=1 REPAIR_FORCE=rescue repair_file "$full_src";;
        mp4box)  repair_mp4box "$full_src" "$(dirname -- "$full_src")" && ok "Saved: $(pretty "$RM_OUT")";;
        untrunc) repair_untrunc "$full_src" "$ref" "$(dirname -- "$full_src")" && ok "Saved: $(pretty "$RM_OUT")";;
      esac
      return 0
    fi
    rm -rf -- "$td"; return 0
  fi
  # keep the winner next to the original
  out=${r_out[win]}
  kept=$(unique_file "$(dirname -- "$full_src")" "$(basename -- "${full_src%.*}")_repaired" "${out##*.}")
  mv -f -- "$out" "$kept"; keep_dates "$full_src" "$kept"
  ok "Kept: $(pretty "$kept")"
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$kept" >/dev/null 2>&1 & }
  rm -rf -- "$td"
  return 0
}
repair_file() {   # $1 src, $2 optional "[i/n] " tag -> TV-friendly MP4
  local src=$(readlink -f -- "$1") tag=${2:-}
  local name base dir out tmp rc t0=$SECONDS in_sz out_sz saved need tier
  local vfix=0 afix=0 vf="" fps_arg="" fps_show="" abr=192 vfps=0 stereo=""
  local vst ast b_timing b_ts b_vts b_vinfo b_ainfo b_fast b_gap n_vst n_ast n_gap negts=0 c
  local after_timing="?" after_ts="?" after_fast="?" nsubs extra_audio src_dur rescued=0 rstat rvf has_audio out2 vdone=0
  local -a vreasons=() areasons=() fargs=() venc=() aargs=() fast=() meta=()
  name=$(basename -- "$src"); in_sz=$(fsize "$src")
  if ! diag_probe "$src"; then
    # damaged headers: try the structure tools (MP4Box, untrunc) before giving up
    if repair_structural "$src" "$tag"; then return 0; fi
    err "${tag}Cannot read this video (damaged or not a video): $name"
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (unreadable)" "$src" ""
    tally fail; return 1
  fi
  diag_vfr_scan "$src"; diag_faststart "$src"
  src_dur=$D_DUR; has_audio=$D_ANUM
  [[ -n $D_CTIME ]] && meta=(-metadata "creation_time=$D_CTIME")
  case $D_TRC in smpte2084|arib-std-b67) warn "${tag}HDR video: converting to 8-bit SDR can look washed out. Keep the original if colours matter.";; esac
  vst=$(num_or0 "$D_VSTART"); ast=$(num_or0 "$D_ASTART")
  dir=${REPAIR_OUTDIR:-$(dirname -- "$src")}; base=${name%.*}
  printf '  %s%s%s %dx%d %s %s | %s fps, 1/%s | %s | %s%s\n' "$tag" "$C_D" "$(trunc "$name")" \
    "$D_W" "$D_H" "$D_VCODEC" "$D_PIX" "$(frac2dec "$D_AFPS")" \
    "$( (( D_VTS > 0 )) && echo "$D_VTS" || echo "?" )" "$(fmt_time "$D_DUR")" \
    "$(human "$in_sz")" "$C_0"

  # ---- decide what has to be fixed (re-encode ONLY what is broken)
  if (( D_ROUND )); then vfix=1; vreasons+=("rounded timestamps")
  elif (( D_VFR )); then vfix=1; vreasons+=("variable frame rate"); fi
  [[ $D_VCODEC != h264 ]] && { vfix=1; vreasons+=("codec $D_VCODEC"); }
  [[ $D_PIX != yuv420p ]] && { vfix=1; vreasons+=("pixel format $D_PIX"); }
  if (( D_W % 2 != 0 || D_H % 2 != 0 )); then vfix=1; vreasons+=("odd ${D_W}x${D_H} size"); fi
  if (( D_ANUM > 0 )); then
    case $D_ACODEC in aac|ac3|eac3) ;; *) afix=1; areasons+=("codec $D_ACODEC");; esac
    [[ $D_ARATE == 48000 ]] || { afix=1; areasons+=("${D_ARATE:-no} Hz sample rate"); }
    if (( REPAIR_STEREO && D_ACH > 2 )); then afix=1; areasons+=("${D_ACH}-channel audio"); fi
    (( D_ACH > 2 )) && abr=256
  fi
  [[ -n $REPAIR_FPS ]] && { vfix=1; vreasons+=("forced --fps"); }
  case $REPAIR_FORCE in
    rebuild|rescue) vfix=1; afix=$(( D_ANUM > 0 ? 1 : 0 )); vreasons+=("forced $REPAIR_FORCE");;
  esac
  extra_audio=$(( D_ANUM > 1 ? D_ANUM - 1 : 0 ))
  nsubs=$D_NSUBS
  awk -v v="$vst" -v a="$ast" 'BEGIN{ if (v < -0.005 || a < -0.005) exit 1 }' || negts=1
  b_timing="CFR + exact ticks"
  (( D_ROUND )) && b_timing="CFR + rounded ticks"
  (( D_VFR && ! D_ROUND )) && b_timing="VFR (uneven)"
  b_ts="exact"; (( D_TSX == 0 )) && b_ts="uneven"; (( D_ROUND )) && b_ts="rounded"; (( D_TSX == -1 )) && b_ts="?"
  b_vts=$D_VTS
  b_vinfo="$D_VCODEC $D_PIX"
  b_ainfo="no audio"; (( D_ANUM > 0 )) && b_ainfo="$D_ACODEC ${D_ARATE} Hz"
  b_fast="faststart"; [[ $D_FAST == 0 ]] && b_fast="moov at end"
  [[ $D_FMT != mov ]] && b_fast="$D_FMT"
  b_gap=$(awk -v a="$ast" -v v="$vst" 'BEGIN{ d = a - v; if (d < 0) d = -d; printf "%d ms", d * 1000 }')

  if (( vfix == 0 && afix == 0 && D_FAST == 1 && negts == 0 )) && [[ $D_FMT == mov ]]; then
    ok "${tag}Already TV-friendly (H.264, constant rate, exact timestamps, safe audio, faststart) - nothing to do."
    add_result "$name" "$(human "$in_sz")" "-" "0%" "-" "NO FIX NEEDED" "$src" ""
    return 0
  fi

  # ---- speed tier: the cheapest fix that actually solves the problem
  tier="full rebuild (video + audio)"
  if   (( vfix == 0 && afix == 0 )); then tier="remux only - seconds, no re-encode"
  elif (( vfix == 0 && afix == 1 )); then tier="fast - audio rebuild only, video copied"
  elif (( D_ANUM == 0 || afix == 0 )); then tier="video rebuild, audio copied"
  fi

  # ---- constant frame rate target (snap to the nearest standard rate)
  if (( vfix )); then
    vfps=$D_FPSMED
    awk -v x="$vfps" 'BEGIN{ exit !(x + 0 > 1) }' || vfps=$(frac2dec "$D_AFPS")
    [[ -n $REPAIR_FPS ]] && vfps=$(frac2dec "$REPAIR_FPS")
    read -r fps_arg fps_show < <(snap_fps "$vfps")
    if (( REPAIR_OLDTV )) && awk -v x="$fps_show" 'BEGIN{ exit !(x > 30.5) }'; then
      fps_arg=30; fps_show="30.000"; info "Ultra-TV mode: frame rate capped at 30 fps."
    fi
    vf="fps=$fps_arg"
    if (( D_W % 2 != 0 || D_H % 2 != 0 )); then vf="scale=trunc(iw/2)*2:trunc(ih/2)*2,$vf"; fi
    case $D_FIELD in tt|bb|tb|bt) (( DEINT )) && { vf="yadif=mode=0:parity=-1:deint=1,$vf"; info "${tag}Interlaced picture - deinterlacing while re-encoding."; };; esac
  fi

  # ---- video filter RESCUE mode would need (target rate + even size), kept ready now
  rvf=$vf
  if [[ -z $rvf ]]; then
    vfps=$D_FPSMED
    awk -v x="$vfps" 'BEGIN{ exit !(x + 0 > 1) }' || vfps=$(frac2dec "$D_AFPS")
    read -r fps_arg fps_show < <(snap_fps "$vfps")
    rvf="fps=$fps_arg"
    if (( D_W % 2 != 0 || D_H % 2 != 0 )); then rvf="scale=trunc(iw/2)*2:trunc(ih/2)*2,$rvf"; fi
    case $D_FIELD in tt|bb|tb|bt) (( DEINT )) && rvf="yadif=mode=0:parity=-1:deint=1,$rvf";; esac
  fi

  # ---- plan + confirmation (interactive mode only)
  if (( REPAIR_AUTO == 0 )); then
    while true; do
      printf '\n%s== Repair plan ==%s\n' "$C_B" "$C_0"
      printf '  Mode  : %s\n' "$tier"
      if (( vfix )); then
        printf '  Video : %sre-encode%s H.264 %s profile, CRF %s @ %s, %s fps%s\n' "$C_Y" "$C_0" \
          "$( (( REPAIR_OLDTV )) && echo Main || echo High )" "$REPAIR_CRF" "$REPAIR_PRESET" "$fps_show" \
          "$( [[ $REPAIR_PRESET == veryfast && $REPAIR_CRF == 16 ]] && printf ' (turbo: = CRF 18 @ medium quality, ~2x faster)' )"
        printf '         fixes : %s\n' "$(IFS=', '; printf '%s' "${vreasons[*]}")"
      else
        printf '  Video : %sstream copy%s (already fine - no quality loss)\n' "$C_G" "$C_0"
      fi
      if (( D_ANUM == 0 )); then
        printf '  Audio : (file has no audio)\n'
      elif (( afix )); then
        (( REPAIR_STEREO && D_ACH > 2 )) && stereo=", stereo"
        printf '  Audio : %sre-encode%s AAC %s kbps, 48000 Hz%s\n' "$C_Y" "$C_0" "$abr" "$stereo"
        printf '         fixes : %s\n' "$(IFS=', '; printf '%s' "${areasons[*]}")"
      else
        printf '  Audio : %sstream copy%s (already fine - no quality loss)\n' "$C_G" "$C_0"
      fi
      printf '  Output: MP4 + faststart + exact frame timestamps\n'
      printf '          built on fast local storage, moved here when done\n'
      (( extra_audio > 0 )) && printf '          %d extra audio track(s) will be dropped\n' "$extra_audio"
      (( nsubs > 0 )) && printf '  Subs  : %d track(s) saved as .srt next to the video\n' "$nsubs"
      printf '  y) start    q) change quality    b) cancel\n'
      read -r -p "> " c || return 1
      case ${c,,} in
        y|"") break;;
        b) return 1;;
        q) REPAIR_CRF=$(ask_int "CRF quality (10-28; 16 turbo = 18 medium quality)" 10 28 "$REPAIR_CRF")
           REPAIR_PRESET=$(ask "Encoder speed (ultrafast..veryslow)" "$REPAIR_PRESET");;
      esac
    done
  else
    info "${tag}Plan: $tier$( (( vfix )) && printf ' - %s' "$(IFS=', '; printf '%s' "${vreasons[*]}")" )$( (( afix && D_ANUM > 0 )) && printf ' + audio fix' )$( (( extra_audio > 0 )) && printf ' (+%d extra audio track(s) dropped)' "$extra_audio" )"
  fi

  # ---- run the repair (output is BUILT on fast local storage first, so
  #      ffmpeg's faststart index shift can never fail on Android storage)
  out=$(unique_file "$dir" "${base}_repaired" "mp4")
  need=$(( in_sz + 65536 ))
  (( vfix )) && need=$(( in_sz * 3 / 4 + 1048576 ))
  if ! space_check "$dir" "$need"; then
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (no space)" "$src" ""
    tally fail; return 1
  fi
  out_tmp "$out" "$need"; tmp=$OT_TMP; CUR_TMP=$tmp
  fast=(-movflags +faststart); (( OT_DIRECT )) && fast=()
  mkdir -p "$CONF_DIR" 2>/dev/null
  EDUR=$D_DUR
  fargs=(-fflags +genpts -i "$src" -map 0:v:0)
  (( D_ANUM > 0 )) && fargs+=(-map 0:a:0)
  if (( vfix )); then
    if (( REPAIR_OLDTV )); then
      venc=(-c:v libx264 -preset "$REPAIR_PRESET" -crf "$REPAIR_CRF" -pix_fmt yuv420p -profile:v main -bf 0)
    else
      venc=(-c:v libx264 -preset "$REPAIR_PRESET" -crf "$REPAIR_CRF" -pix_fmt yuv420p -profile:v high)
    fi
    (( THREADS_PER_JOB > 0 )) && venc+=(-threads "$THREADS_PER_JOB")
    fargs+=(-vf "$vf" "${venc[@]}")
  else
    fargs+=(-c:v copy)
  fi
  if (( D_ANUM > 0 )); then
    if (( afix )); then
      aargs=(-af "aresample=48000:async=1" -c:a aac -b:a "${abr}k")
      (( REPAIR_STEREO && D_ACH > 2 )) && aargs+=(-ac 2)
    else
      aargs=(-c:a copy)
    fi
    fargs+=("${aargs[@]}")
  fi
  # no forced timescale: ffmpeg writes an exact 1/fps base (e.g. 1/24000 with
  # uniform 1001-tick frames) - the old forced 90000 planted rounding on
  # 23.976 fps films, which itself caused gradual drift on TVs
  fargs+=(-sn -map_metadata -1 -map_chapters -1 "${meta[@]}" -muxdelay 0 -avoid_negative_ts make_zero \
    "${fast[@]}" -max_muxing_queue_size 4096 -f mp4 "$tmp")
  if [[ $REPAIR_FORCE == rescue ]]; then rc=1
  else run_ffmpeg "repair" 1 1 "${fargs[@]}"; rc=$?; fi
  if (( rc != 0 )) || [[ ! -s $tmp ]]; then
    # ---- RESCUE MODE: damaged data -> skip it and rebuild video + audio cleanly
    rm -f -- "$tmp"
    [[ $REPAIR_FORCE == rescue ]] || warn "${tag}First attempt failed - trying RESCUE mode (re-encodes everything, skips damaged data)."
    rescued=1
    repair_rescue_run
    rc=$?
  fi
  CUR_TMP=""
  if (( rc != 0 )) || [[ ! -s $tmp ]]; then
    err "${tag}Repair failed even in rescue mode (ffmpeg exit $rc). Last log lines:"
    tail -n 6 "${LOGF:-$LOG}" | sed 's/^/    /' >&2
    rm -f -- "$tmp"
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED" "$src" ""
    tally fail
    return 1
  fi
  claim_file "$out"; out=$CLAIMED
  if ! commit_out "$tmp" "$out"; then
    err "${tag}Could not move the repaired file into place - is the destination writable?"
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED (move)" "$src" ""
    tally fail
    return 1
  fi
  keep_dates "$src" "$out"
  # ---- pre-check: a stream-copied/remuxed file keeps any damage - escalate to RESCUE once
  if (( rescued == 0 )); then
    VERIFY_OK=0
    if diag_probe "$out"; then repair_verify "$out" "$src_dur"; fi
    (( VERIFY_OK )) && vdone=1
    if (( ! VERIFY_OK )); then
      warn "${tag}The result did not pass the check ($VERIFY_NOTE) - rebuilding in RESCUE mode."
      out2=$(unique_file "$dir" "${base}_repaired" "mp4")
      out_tmp "$out2" "$(( in_sz * 3 / 4 + 1048576 ))"; tmp=$OT_TMP; CUR_TMP=$tmp
      fast=(-movflags +faststart); (( OT_DIRECT )) && fast=()
      repair_rescue_run; rc=$?
      CUR_TMP=""
      claim_file "$out2"; out2=$CLAIMED
      if (( rc == 0 )) && [[ -s $tmp ]] && commit_out "$tmp" "$out2"; then
        rm -f -- "$out"; mv -f -- "$out2" "$out"; keep_dates "$src" "$out"; rescued=1
      else
        warn "${tag}Rescue mode could not improve it - keeping the first result."
        rm -f -- "$tmp" "$out2"
      fi
    fi
  fi
  (( nsubs > 0 )) && extract_subs_silent "$src" "${out%.*}"
  out_sz=$(fsize "$out")

  # ---- verify: show what changed, and check the result really is sound
  VERIFY_OK=0; VERIFY_NOTE="the repaired file cannot be read back"
  if diag_probe "$out" && diag_vfr_scan "$out" && diag_faststart "$out"; then
    if (( vdone )); then VERIFY_OK=1; VERIFY_NOTE=""; else repair_verify "$out" "$src_dur"; fi
    n_vst=$(num_or0 "$D_VSTART"); n_ast=$(num_or0 "$D_ASTART")
    n_gap=$(awk -v a="$n_ast" -v v="$n_vst" 'BEGIN{ d = a - v; if (d < 0) d = -d; printf "%d", d * 1000 }')
    after_timing="CFR + exact ticks"
    (( D_ROUND )) && after_timing="${C_R}still rounded!${C_0}"
    (( D_VFR && ! D_ROUND )) && after_timing="${C_R}still uneven!${C_0}"
    after_ts="exact (1/$D_VTS)"
    (( D_TSX == 0 )) && after_ts="uneven (1/$D_VTS)"
    (( D_TSX == -1 )) && after_ts="?"
    (( D_FAST == 1 )) && after_fast="faststart"
    printf '\n  %s-------------- before -> after --------------%s\n' "$C_D" "$C_0"
    printf '  %-14s %-24s -> %s\n' "Frame timing" "$b_timing" "$after_timing"
    printf '  %-14s %-24s -> %s\n' "Timestamps" "${b_ts} (1/$b_vts)" "$after_ts"
    printf '  %-14s %-24s -> %s\n' "Video" "$b_vinfo" "$D_VCODEC $D_PIX"
    printf '  %-14s %-24s -> %s\n' "Audio" "$b_ainfo" \
      "$( (( D_ANUM == 0 )) && echo "no audio" || echo "$D_ACODEC $D_ARATE Hz")"
    printf '  %-14s %-24s -> %s\n' "MP4 index" "$b_fast" "$after_fast"
    printf '  %-14s %-24s -> %s\n' "A/V start gap" "$b_gap" "${n_gap} ms"
    if (( n_gap > 150 )); then
      info "Audio starts $n_gap ms after the video - if lips look late, run:"
      info "  vc --sync-shift -$n_gap $(basename -- "$out")"
    fi
  fi
  saved=$(awk -v a="$in_sz" -v b="$out_sz" 'BEGIN{ if (a+0<=0) { print "0%"; exit }
    d=(1-b/a)*100; printf "%s%.0f%%", (d>=0 ? "-" : "+"), (d>=0 ? d : -d) }')
  rstat="REPAIRED"; (( rescued )) && rstat="REPAIRED (rescue)"
  if (( VERIFY_OK )); then
    ok "${tag}Repaired + verified: $(basename -- "$out")  $(human "$in_sz") -> $(human "$out_sz")  (${saved}, $(fmt_time $(( SECONDS - t0 ))))"
  else
    warn "${tag}Repaired, but please CHECK the result: $VERIFY_NOTE"
    rstat="REPAIRED (CHECK)"
  fi
  (( rescued )) && info "  Rescue mode skipped damaged data: a few frames may be missing - watch the result once."
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
  LAST_OUT=$out
  add_result "$name" "$(human "$in_sz")" "$(human "$out_sz")" "${saved}" "$(fmt_time $(( SECONDS - t0 )))" "$rstat" "$src" "$out"
  tally ok "$in_sz" "$out_sz"
  if (( REPAIR_AUTO == 0 )); then yesno "Open it now?" n && open_file "$out"; fi
  return 0
}

quickfix_file() {   # $1 src, $2 optional tag -> remux to a clean faststart MP4 (seconds)
  local src=$(readlink -f -- "$1") tag=${2:-}
  local name base dir out tmp rc t0=$SECONDS in_sz out_sz nsubs src_dur qstat
  local s_round s_vfr s_vcodec s_acodec s_arate s_anum
  local -a fargs=() fast=() meta=()
  name=$(basename -- "$src"); in_sz=$(fsize "$src")
  if ! diag_probe "$src"; then
    err "${tag}Cannot read this video (damaged or not a video): $name"
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (unreadable)" "$src" ""
    tally fail; return 1
  fi
  diag_vfr_scan "$src"
  src_dur=$D_DUR; nsubs=$D_NSUBS
  s_round=$D_ROUND; s_vfr=$D_VFR; s_vcodec=$D_VCODEC; s_acodec=$D_ACODEC; s_arate=$D_ARATE; s_anum=$D_ANUM
  [[ -n $D_CTIME ]] && meta=(-metadata "creation_time=$D_CTIME")
  dir=${REPAIR_OUTDIR:-$(dirname -- "$src")}; base=${name%.*}
  printf '  %s%s%s %dx%d %s %s | %s | %s%s\n' "$tag" "$C_D" "$(trunc "$name")" \
    "$D_W" "$D_H" "$D_VCODEC" "$D_PIX" "$(fmt_time "$D_DUR")" "$(human "$in_sz")" "$C_0"
  out=$(unique_file "$dir" "${base}_fixed" "mp4")
  if ! space_check "$dir" "$(( in_sz + 1048576 ))"; then
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (no space)" "$src" ""
    tally fail; return 1
  fi
  out_tmp "$out" "$(( in_sz + 65536 ))"; tmp=$OT_TMP; CUR_TMP=$tmp
  fast=(-movflags +faststart); (( OT_DIRECT )) && fast=()
  EDUR=$D_DUR
  mkdir -p "$CONF_DIR" 2>/dev/null
  fargs=(-fflags +genpts -i "$src" -map 0:v:0)
  (( s_anum > 0 )) && fargs+=(-map 0:a:0)
  fargs+=(-c copy -sn -map_metadata -1 -map_chapters -1 "${meta[@]}" -muxdelay 0 -avoid_negative_ts make_zero \
    "${fast[@]}" -max_muxing_queue_size 4096 -f mp4 "$tmp")
  run_ffmpeg "quickfix" 1 1 "${fargs[@]}"
  rc=$?; CUR_TMP=""
  if (( rc != 0 )) || [[ ! -s $tmp ]]; then
    err "${tag}Quick fix failed (ffmpeg exit $rc). Last log lines:"
    tail -n 6 "${LOGF:-$LOG}" | sed 's/^/    /' >&2
    rm -f -- "$tmp"
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED (try Auto-Repair)" "$src" ""
    tally fail
    return 1
  fi
  claim_file "$out"; out=$CLAIMED
  if ! commit_out "$tmp" "$out"; then
    err "${tag}Could not move the fixed file into place."
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED (move)" "$src" ""
    tally fail
    return 1
  fi
  keep_dates "$src" "$out"
  (( nsubs > 0 )) && extract_subs_silent "$src" "${out%.*}"
  out_sz=$(fsize "$out")
  qstat="QUICKFIXED"
  VERIFY_OK=0; VERIFY_NOTE="the fixed file cannot be read back"
  if diag_probe "$out"; then repair_verify "$out" "$src_dur"; fi
  if (( VERIFY_OK )); then
    ok "${tag}Fixed + verified: $(basename -- "$out")  $(human "$in_sz") -> $(human "$out_sz")  ($(fmt_time $(( SECONDS - t0 ))))"
  else
    warn "${tag}Fixed, but please CHECK the result: $VERIFY_NOTE"; qstat="QUICKFIXED (CHECK)"
  fi
  (( s_round )) && warn "Timestamps are still rounded (gradual TV drift) - run Auto-Repair to rebuild them."
  (( s_vfr && ! s_round )) && warn "Video is still variable frame rate - run Auto-Repair to stop the drift."
  [[ $s_vcodec != h264 ]] && warn "Video codec kept as '$s_vcodec' - run Auto-Repair to convert to H.264."
  if (( s_anum > 0 )); then
    case $s_acodec in aac|ac3|eac3) ;; *) warn "Audio codec kept as '$s_acodec' - run Auto-Repair to convert to AAC.";; esac
    [[ $s_arate == 48000 ]] || warn "Audio kept at ${s_arate:-?} Hz - run Auto-Repair to resample to 48 kHz."
  fi
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
  LAST_OUT=$out
  add_result "$name" "$(human "$in_sz")" "$(human "$out_sz")" "0%" "$(fmt_time $(( SECONDS - t0 )))" "$qstat" "$src" "$out"
  tally ok "$in_sz" "$out_sz"
  if (( REPAIR_AUTO == 0 )); then yesno "Open it now?" n && open_file "$out"; fi
  return 0
}

sync_shift_file() {   # $1 src  $2 milliseconds (positive = delay the audio)
  local src=$(readlink -f -- "$1") ms=$2 off name base dir out tmp rc t0=$SECONDS in_sz out_sz nsubs src_dur sstat slack
  local -a aargs=() fast=() meta=()
  name=$(basename -- "$src"); in_sz=$(fsize "$src")
  [[ $ms =~ ^-?[0-9]+$ ]] || { err "Shift must be a number of milliseconds (e.g. 250 or -250)."; return 1; }
  (( ms == 0 )) && { err "A shift of 0 ms does nothing."; return 1; }
  (( ms > 10000 || ms < -10000 )) && { err "Use a shift between -10000 and 10000 ms."; return 1; }
  if ! diag_probe "$src"; then
    err "Cannot read this video (damaged or not a video): $name"
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (unreadable)" "$src" ""
    tally fail; return 1
  fi
  if (( D_ANUM == 0 )); then
    err "This file has no audio track: $name"
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (no audio)" "$src" ""
    tally fail; return 1
  fi
  src_dur=$D_DUR; nsubs=$D_NSUBS
  [[ -n $D_CTIME ]] && meta=(-metadata "creation_time=$D_CTIME")
  off=$(awk -v m="$ms" 'BEGIN{ printf "%.3f", m / 1000 }')
  slack=$(awk -v m="$ms" 'BEGIN{ if (m < 0) m = -m; printf "%.3f", m / 1000 }')
  base=${name%.*}; dir=$(dirname -- "$src")
  if (( ms > 0 )); then info "Delaying audio by ${ms} ms (audio was too early)."
  else info "Advancing audio by ${ms#-} ms (audio was too late)."; fi
  case $D_ACODEC in
    aac|mp3|ac3|eac3) aargs=(-c:a copy);;
    *) aargs=(-c:a aac -b:a 192k -af "aresample=async=1")
       warn "Audio re-encoded to AAC ('$D_ACODEC' is not safe in MP4).";;
  esac
  out=$(unique_file "$dir" "${base}_shifted" "mp4")
  if ! space_check "$dir" "$(( in_sz + 1048576 ))"; then
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (no space)" "$src" ""
    tally fail; return 1
  fi
  out_tmp "$out" "$(( in_sz + 65536 ))"; tmp=$OT_TMP; CUR_TMP=$tmp
  fast=(-movflags +faststart); (( OT_DIRECT )) && fast=()
  EDUR=$D_DUR
  mkdir -p "$CONF_DIR" 2>/dev/null
  run_ffmpeg "shift" 1 1 -i "$src" -itsoffset "$off" -i "$src" \
    -map 0:v:0 -map 1:a:0 -c:v copy "${aargs[@]}" -sn -map_metadata -1 "${meta[@]}" \
    -avoid_negative_ts make_zero -muxdelay 0 "${fast[@]}" \
    -max_muxing_queue_size 4096 -f mp4 "$tmp"
  rc=$?; CUR_TMP=""
  if (( rc != 0 )) || [[ ! -s $tmp ]]; then
    err "Audio shift failed (ffmpeg exit $rc). Last log lines:"
    tail -n 6 "${LOGF:-$LOG}" | sed 's/^/    /' >&2
    rm -f -- "$tmp"
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED" "$src" ""
    tally fail
    return 1
  fi
  claim_file "$out"; out=$CLAIMED
  if ! commit_out "$tmp" "$out"; then
    err "Could not move the shifted file into place."
    add_result "$name" "$(human "$in_sz")" "-" "-" "$(fmt_time $(( SECONDS - t0 )))" "FAILED (move)" "$src" ""
    tally fail
    return 1
  fi
  keep_dates "$src" "$out"
  (( nsubs > 0 )) && extract_subs_silent "$src" "${out%.*}"
  out_sz=$(fsize "$out")
  sstat="SHIFTED"
  VERIFY_OK=0; VERIFY_NOTE="the shifted file cannot be read back"
  if diag_probe "$out"; then
    ok "New start times - video: $(num_or0 "$D_VSTART") s, audio: $(num_or0 "$D_ASTART") s"
    repair_verify "$out" "$(awk -v d="$src_dur" -v o="$off" 'BEGIN{ printf "%.3f", d + ((o > 0) ? o : 0) }')" "$slack"
  fi
  if (( VERIFY_OK )); then ok "Shifted + verified: $(pretty "$out")  ($(human "$in_sz") -> $(human "$out_sz"))"
  else warn "Shifted, but please CHECK the result: $VERIFY_NOTE"; sstat="SHIFTED (CHECK)"; fi
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
  add_result "$name" "$(human "$in_sz")" "$(human "$out_sz")" "0%" "$(fmt_time $(( SECONDS - t0 )))" "$sstat" "$src" "$out"
  tally ok "$in_sz" "$out_sz"
  if (( REPAIR_AUTO == 0 )); then yesno "Open it now?" n && open_file "$out"; fi
  return 0
}


queue_run() {   # $1 label  $2 function(src, tag): runs it over the WHOLE queue, one after another (or -j in parallel)
  local label=$1 fn=$2
  (( ${#SELECTED[@]} )) || { err "No videos selected."; return 1; }
  local prev_auto=$REPAIR_AUTO
  REPAIR_AUTO=1
  mkdir -p "$CONF_DIR"; : > "$LOG"
  RESULTS=(); N_OK=0; N_FAIL=0; TOTAL_IN=0; TOTAL_OUT=0; BATCH_T0=$SECONDS
  BATCH_TMP=$(mktemp -d) || { err "Cannot create temp dir."; REPAIR_AUTO=$prev_auto; return 1; }
  wake_lock
  [[ -z $VC_NOSTAGE ]] && stage_root   # one shared build area: parallel children inherit it
  detect_ff_caps
  local i=0 n=${#SELECTED[@]} f st a b
  (( n > 1 )) && calc_threads "$PARALLEL_JOBS" || calc_threads 1
  if (( PARALLEL_JOBS > 1 && n > 1 )); then
    info "$label: up to $PARALLEL_JOBS files at once ($n total, $THREADS_PER_JOB threads each)"
    QFN=$fn JOBFN=_job_queue par_batch
    [[ -f $BATCH_TMP/results ]] && mapfile -t RESULTS < "$BATCH_TMP/results"
    if [[ -f $BATCH_TMP/stats ]]; then
      while read -r st a b; do
        case $st in
          ok)   N_OK=$(( N_OK + 1 )); TOTAL_IN=$(( TOTAL_IN + a )); TOTAL_OUT=$(( TOTAL_OUT + b ));;
          fail) N_FAIL=$(( N_FAIL + 1 ));;
        esac
      done < "$BATCH_TMP/stats"
    fi
    cat "$BATCH_TMP"/log_* >> "$LOG" 2>/dev/null
  else
    for f in "${SELECTED[@]}"; do
      i=$(( i + 1 ))
      printf '\n%s== %s [%d/%d]: %s ==%s\n' "$C_B" "$label" "$i" "$n" "$(basename -- "$f")" "$C_0"
      "$fn" "$f" "[$i/$n] " || true
      printf '  %s%d of %d done  (ok %d, failed %d)%s\n' "$C_D" "$i" "$n" "$N_OK" "$N_FAIL" "$C_0"
    done
  fi
  rm -rf "$BATCH_TMP"; BATCH_TMP=""
  wake_unlock
  print_summary
  notify "$label finished: $N_OK ok, $N_FAIL failed"
  REPAIR_AUTO=$prev_auto
  (( N_FAIL == 0 ))
}
repair_batch() { queue_run "Repair" repair_file; }
q_shift()      { sync_shift_file "$1" "$QUEUE_MS"; }
ask_shift_ms() {   # asks ONCE -> QUEUE_MS (valid, non-zero) ; 1 = cancelled
  local ms
  echo " Positive = delay the audio (sound is too early)."
  echo " Negative = advance the audio (sound is too late)."
  echo " Example: 250    or    -250        (applies to every queued video)"
  ms=$(ask "Shift audio by (ms)" "")
  [[ $ms =~ ^-?[0-9]+$ ]] && (( ms != 0 && ms >= -10000 && ms <= 10000 )) || { [[ -n $ms ]] && warn "Use a whole number of ms between -10000 and 10000, not 0."; return 1; }
  QUEUE_MS=$ms
}
diag_queue() {   # diagnose every queued video; offers to repair exactly the ones with problems
  local f i=0 n=${#SELECTED[@]} brief=0 np pr bad=0 good=0 unread=0
  local -a fix=() saved=()
  (( n > 3 )) && brief=1
  for f in "${SELECTED[@]}"; do
    i=$(( i + 1 ))
    if (( brief )); then
      diag_report "$f" >/dev/null 2>&1; np=$DIAG_NPROBS
      if   (( np < 0 )); then printf ' %s[%d/%d]%s %s✘%s %s - cannot be read\n' "$C_D" "$i" "$n" "$C_0" "$C_R" "$C_0" "$(trunc "$(basename -- "$f")")"; unread=$(( unread + 1 ))
      elif (( np == 0 )); then printf ' %s[%d/%d]%s %s✔%s %s - ok\n' "$C_D" "$i" "$n" "$C_0" "$C_G" "$C_0" "$(trunc "$(basename -- "$f")")"; good=$(( good + 1 ))
      else
        printf ' %s[%d/%d]%s %s!%s %s - %d problem(s)\n' "$C_D" "$i" "$n" "$C_0" "$C_Y" "$C_0" "$(trunc "$(basename -- "$f")")" "$np"
        for pr in "${DIAG_PROBS[@]}"; do printf '          %s%s%s\n' "$C_D" "$(trunc "$pr")" "$C_0"; done
        fix+=("$f"); bad=$(( bad + 1 ))
      fi
    else
      diag_report "$f" || true; np=$DIAG_NPROBS
      if   (( np < 0 )); then unread=$(( unread + 1 ))
      elif (( np == 0 )); then good=$(( good + 1 ))
      else fix+=("$f"); bad=$(( bad + 1 )); fi
    fi
  done
  (( n > 1 )) && printf '\n%s== Diagnosis finished ==%s  %d ok, %d need repair, %d unreadable\n' "$C_B" "$C_0" "$good" "$bad" "$unread"
  if (( bad > 0 )) && is_tty && yesno "Auto-repair the $bad video(s) with problems now, one after another?" y; then
    saved=("${SELECTED[@]}"); SELECTED=("${fix[@]}")
    repair_batch
    SELECTED=("${saved[@]}")
  fi
  return 0
}
need_queue() {   # opens the finder when the queue is empty
  (( ${#SELECTED[@]} )) || find_videos multi
  (( ${#SELECTED[@]} )) || { warn "Nothing selected."; sleep 1; return 1; }
}

queue_pick() {   # $1 label -> PICKED = the chosen part of the queue (one, several or all). 1 = cancelled
  local label=$1 n=${#SELECTED[@]} i ans tok lo hi k added
  local -A got=()
  PICKED=()
  (( n == 0 )) && return 1
  if (( n == 1 )) || ! [[ -t 0 && -t 1 ]]; then PICKED=("${SELECTED[@]}"); return 0; fi
  printf '\n%s%s%s - which of your %d queued videos?\n' "$C_B" "$label" "$C_0" "$n"
  for (( i = 0; i < n && i < 30; i++ )); do
    fsize_v "${SELECTED[i]}"
    printf ' %2d) %8s  %s\n' $(( i + 1 )) "$(human "$FSZ")" "$(trunc "$(basename -- "${SELECTED[i]}")")"
  done
  (( n > 30 )) && printf '  %s... %d more (their numbers work too)%s\n' "$C_D" $(( n - 30 )) "$C_0"
  echo " a or Enter = ALL     one number = just that video"
  echo " several: 1 3 5-7     b = cancel"
  while true; do
    read -r -p "> " ans || return 1
    ans=${ans//,/ }
    case ${ans,,} in
      ""|a|all) PICKED=("${SELECTED[@]}"); return 0;;
      b|0|q) return 1;;
    esac
    got=(); PICKED=(); added=0
    for tok in $ans; do
      if   [[ $tok =~ ^[0-9]+$ ]]; then lo=$tok; hi=$tok
      elif [[ $tok =~ ^([0-9]+)-([0-9]+)$ ]]; then lo=${BASH_REMATCH[1]}; hi=${BASH_REMATCH[2]}
      else continue; fi
      for (( k = lo; k <= hi; k++ )); do
        if (( k >= 1 && k <= n )) && [[ -z ${got[$k]-} ]]; then got[$k]=1; PICKED+=("${SELECTED[k-1]}"); added=$(( added + 1 )); fi
      done
    done
    (( added > 0 )) && return 0
    warn "Type a (all), one number, or several like 1 3 5-7."
  done
}
run_on_picked() {   # $1 label, rest = command; runs it with the queue temporarily narrowed to the picked videos
  local label=$1 rc
  shift
  queue_pick "$label" || return 1
  local -a saved=("${SELECTED[@]}")
  SELECTED=("${PICKED[@]}")
  "$@"; rc=$?
  SELECTED=("${saved[@]}")
  return $rc
}
_rm_repair() { if (( ${#SELECTED[@]} == 1 )); then repair_file "${SELECTED[0]}"; else repair_batch; fi; }
_rm_quick()  { if (( ${#SELECTED[@]} == 1 )); then REPAIR_AUTO=0 quickfix_file "${SELECTED[0]}"; else queue_run "Quick fix" quickfix_file; fi; }
_rm_lab()    {
  (( ${#SELECTED[@]} == 1 )) || { warn "The lab tests one video at a time - pick a single number."; return 1; }
  repair_lab "${SELECTED[0]}"
}
_rm_shift()  {
  ask_shift_ms || return 1
  if (( ${#SELECTED[@]} == 1 )); then sync_shift_file "${SELECTED[0]}" "$QUEUE_MS"; else queue_run "Audio shift" q_shift; fi
}
tool_on_queue() {   # $1 function (uses pick_target)  $2 label: one video, several or all of the queue
  local fn=$1 label=$2 n f i=0 okc=0 failc=0 rc
  local -a failed=()
  if (( ${#SELECTED[@]} == 0 )) && [[ -t 0 && -t 1 ]]; then
    info "$label: pick the videos (a = all of them, numbers, or type a name)"
    find_videos multi
  fi
  (( ${#SELECTED[@]} )) || { warn "Nothing selected."; return 1; }
  queue_pick "$label" || return 1
  n=${#PICKED[@]}
  if (( n == 1 )); then
    FORCE_TARGET=${PICKED[0]}; "$fn"; rc=$?; FORCE_TARGET=""
    return $rc
  fi
  info "$n videos, one after another - the same settings are used for each (asked once)."
  ASK_MEMO_DIR=$(mktemp -d) || { ASK_MEMO_DIR=""; err "Cannot create temp dir."; return 1; }
  wake_lock
  for f in "${PICKED[@]}"; do
    i=$(( i + 1 ))
    printf '\n%s== %s [%d/%d]: %s ==%s\n' "$C_B" "$label" "$i" "$n" "$(basename -- "$f")" "$C_0"
    FORCE_TARGET=$f
    if "$fn"; then okc=$(( okc + 1 )); else failc=$(( failc + 1 )); failed+=("$(basename -- "$f")"); fi
  done
  FORCE_TARGET=""; rm -rf -- "$ASK_MEMO_DIR"; ASK_MEMO_DIR=""
  wake_unlock
  printf '\n%s== %s finished ==%s  %d ok, %d failed\n' "$C_B" "$label" "$C_0" "$okc" "$failc"
  for f in "${failed[@]}"; do printf '   %s✘%s %s\n' "$C_R" "$C_0" "$f"; done
  notify "$label finished: $okc ok, $failc failed"
  return 0
}

repair_menu() {
  local c n i
  while true; do
    clear_screen
    n=${#SELECTED[@]}
    ui_title "Repair & Sync"
    if (( n == 0 )); then printf ' Queue: empty - press 1 to choose videos\n'
    elif (( n == 1 )); then printf ' Queue: %s\n' "$(trunc "$(pretty "${SELECTED[0]}")")"
    else
      printf ' Queue: %d videos - handled one after another, automatically\n' "$n"
      for (( i = 0; i < n && i < 4; i++ )); do printf '   %s- %s%s\n' "$C_D" "$(trunc "$(basename -- "${SELECTED[i]}")")" "$C_0"; done
      (( n > 4 )) && printf '   %s... and %d more%s\n' "$C_D" $(( n - 4 )) "$C_0"
    fi
    printf ' Fixes audio/video drift and playback problems on TVs & USB players.\n\n'
    echo " 1) Choose videos (add to the queue)"
    echo " 2) Diagnose (find out which ones need fixing)"
    echo " 3) Auto-Repair (fixes only what is broken)"
    echo " 4) Quick fix (seconds each, no re-encode)"
    echo " 5) Shift audio by +/- milliseconds"
    echo "    (2-5 ask which of the queued videos: one, several or all)"
    echo " 6) View / edit the queue"
    echo " 7) REPAIR LAB (test every repair method on one video, keep the best)"
    echo " b) back"
    read -r -p "> " c || return
    case $c in
      1) find_videos multi;;
      2) need_queue && { run_on_picked "Diagnose" diag_queue; pause; };;
      3) need_queue && { run_on_picked "Auto-Repair" _rm_repair; pause; };;
      4) need_queue && { run_on_picked "Quick fix" _rm_quick; pause; };;
      5) need_queue && { run_on_picked "Shift audio" _rm_shift; pause; };;
      6) queue_menu;;
      7) need_queue && { run_on_picked "Repair lab (pick ONE video)" _rm_lab; pause; };;
      b|B|"") return;;
    esac
  done
}

# ====================================================== EXTRA TOOLS (v2.0)
make_gif() {
  local src s l w fps out base rc
  pick_target || return 1; src=$PICK_RESULT
  probe "$src" || return 1
  s=$(ask "Start time (90 / 1:30, blank = middle)" "")
  if [[ -n $s ]] && s=$(to_sec "$s"); then :; else s=$(awk -v d="$DUR" 'BEGIN{ t=d/2-2; if (t<0) t=0; printf "%.0f", t }'); fi
  l=$(ask_int "Length in seconds" 1 30 5)
  w=$(ask_int "Width in pixels" 120 1080 480)
  fps=$(ask_int "Frames per second" 5 24 12)
  EDUR=$l
  base=$(basename -- "$src"); base=${base%.*}
  out=$(unique_file "$(dirname -- "$src")" "${base}_gif" "gif")
  mkdir -p "$CONF_DIR" 2>/dev/null
  run_ffmpeg "gif" 1 1 -ss "$s" -t "$l" -i "$src" \
    -vf "fps=$fps,scale=$w:-2:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
    -loop 0 "$out"
  rc=$?
  if (( rc == 0 )) && [[ -s $out ]]; then
    ok "GIF: $(pretty "$out")  ($(human "$(fsize "$out")"))"
    command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
    yesno "Open it now?" n && open_file "$out"
  else
    err "GIF creation failed."; tail -n 5 "$LOG" >&2
    return 1
  fi
  return 0
}

extract_audio() {
  local src c out base args ext rc
  pick_target || return 1; src=$PICK_RESULT
  probe "$src" || return 1
  EDUR=$DUR
  base=$(basename -- "$src"); base=${base%.*}
  echo " 1) Copy original audio (no quality loss, fastest)"
  echo " 2) MP3 192k    3) MP3 128k    4) M4A (AAC) 128k"
  c=$(ask "Choose" "1")
  case $c in
    1) case $SRC_ACODEC in
         aac)    ext=m4a;  args=(-c:a copy);;
         mp3)    ext=mp3;  args=(-c:a copy);;
         opus)   ext=opus; args=(-c:a copy);;
         flac)   ext=flac; args=(-c:a copy);;
         vorbis) ext=ogg;  args=(-c:a copy);;
         *) warn "Stream copy of '$SRC_ACODEC' is unreliable - encoding AAC 128k instead."
            ext=m4a; args=(-c:a aac -b:a 128k);;
       esac;;
    2) ext=mp3; args=(-c:a libmp3lame -b:a 192k);;
    3) ext=mp3; args=(-c:a libmp3lame -b:a 128k);;
    4) ext=m4a; args=(-c:a aac -b:a 128k);;
    *) return 1;;
  esac
  out=$(unique_file "$(dirname -- "$src")" "${base}_audio" "$ext")
  mkdir -p "$CONF_DIR" 2>/dev/null
  run_ffmpeg "audio" 1 1 -i "$src" -vn "${args[@]}" "$out"
  rc=$?
  if (( rc == 0 )) && [[ -s $out ]]; then
    ok "Audio: $(pretty "$out")  ($(human "$(fsize "$out")"))"
    command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
    yesno "Open it now?" n && open_file "$out"
  else
    err "Audio extraction failed."; tail -n 5 "$LOG" >&2
    return 1
  fi
  return 0
}

make_thumb() {
  local src c t out base iv rc
  pick_target || return 1; src=$PICK_RESULT
  probe "$src" || return 1
  base=$(basename -- "$src"); base=${base%.*}
  echo " 1) Single frame (screenshot)"
  echo " 2) Contact sheet (3x3 preview grid)"
  c=$(ask "Choose" "1")
  mkdir -p "$CONF_DIR" 2>/dev/null
  case $c in
    1) t=$(ask "Time (90 / 1:30, blank = middle)" "")
       if [[ -n $t ]] && t=$(to_sec "$t"); then :; else t=$(awk -v d="$DUR" 'BEGIN{ printf "%.0f", d/2 }'); fi
       out=$(unique_file "$(dirname -- "$src")" "${base}_shot" "jpg")
       if ffmpeg -nostdin -hide_banner -loglevel error -y -ss "$t" -i "$src" -frames:v 1 -q:v 2 "$out" 2>>"$LOG"; then
         ok "Saved: $(pretty "$out")"
         yesno "Open it now?" n && open_file "$out"
       else
         err "Screenshot failed."; return 1
       fi;;
    2) iv=$(awk -v d="$DUR" 'BEGIN{ if (d<9) d=9; printf "%.3f", d/9 }')
       out=$(unique_file "$(dirname -- "$src")" "${base}_sheet" "jpg")
       info "Building 3x3 contact sheet..."
       spin_start "contact sheet"
       if ffmpeg -nostdin -hide_banner -loglevel error -y -skip_frame nokey -i "$src" \
            -vf "fps=1/$iv,scale=320:-2,tile=3x3" -frames:v 1 -q:v 3 "$out" 2>>"$LOG"; then
         ok "Saved: $(pretty "$out")"
       else
         warn "Fast keyframe sampling failed - retrying with full decode..."
         if ffmpeg -nostdin -hide_banner -loglevel error -y -i "$src" \
              -vf "fps=1/$iv,scale=320:-2,tile=3x3" -frames:v 1 -q:v 3 "$out" 2>>"$LOG"; then
           ok "Saved: $(pretty "$out")"
         else
           spin_stop; err "Contact sheet failed."; return 1
         fi
       fi
       spin_stop
       yesno "Open it now?" n && open_file "$out";;
    *) return 1;;
  esac
  return 0
}

# --------------------------------------------------------------- info tools ---

# ====================================================== FRAME EXTRACTOR (v2.3)
# Choose a start and an end time: vc creates a NEW folder and writes EVERY
# frame in that range as an image.  Range = [start, end): the frame at the
# start time is included, a frame sitting exactly on the end time is not.
# Frame-exact on constant AND variable frame rate videos (no duplicated or
# dropped frames), free space is checked first, the folder is built on fast
# local storage and moved to its final place in one pass.
frame_fmt_label()  { case $FRAME_FMT in png) echo "PNG (lossless)";; bmp) echo "BMP (raw, fastest, huge)";; webp) echo "WebP (quality $(( 101 - FRAME_Q * 3 )))";; *) echo "JPG (quality $FRAME_Q, 1 = best)";; esac; }
frame_step_label() { case $FRAME_STEP in 0) echo "keyframes only (fastest)";; 1) echo "every frame";; *) echo "one frame in every ${FRAME_STEP}";; esac; }
frame_h_label()    { if (( FRAME_H > 0 )); then echo "max ${FRAME_H}p"; else echo "original size"; fi; }

fmt_tc() {   # seconds -> hh:mm:ss.mmm
  secs_us "$1"
  printf '%02d:%02d:%02d.%03d' $(( SECS_US / 3600000000 )) $(( SECS_US % 3600000000 / 60000000 )) \
    $(( SECS_US % 60000000 / 1000000 )) $(( SECS_US % 1000000 / 1000 ))
}
fmt_tag() {   # seconds -> FMT_TAG like 00-01-30 or 00-01-30.5 (safe in folder names)
  local s=$1 i f=""
  i=${s%%.*}; [[ $s == *.* ]] && f=${s#*.}
  [[ $i =~ ^[0-9]+$ ]] || i=0
  printf -v FMT_TAG '%02d-%02d-%02d' $(( i / 3600 )) $(( i % 3600 / 60 )) $(( i % 60 ))
  f=${f:0:3}; while [[ $f == *0 ]]; do f=${f%0}; done
  [[ -n $f ]] && FMT_TAG+=".$f"
  return 0
}
unique_dir() {   # parent base -> a folder path that does not exist yet (parent is created)
  local parent=$1 base=$2 out n=0
  mkdir -p -- "$parent" 2>/dev/null
  out="$parent/$base"
  while [[ -e $out ]]; do n=$(( n + 1 )); out="$parent/${base}_$n"; done
  printf '%s' "$out"
}
free_bytes() {   # $1 dir -> bytes free there (0 = unknown)
  df -Pk -- "$1" 2>/dev/null | awk 'NR==2 && $4 ~ /^[0-9]+$/ { printf "%.0f", $4 * 1024; f = 1 } END { if (!f) printf "0" }'
}

frames_prepare() {   # FRAME_* settings -> FR_EXT, FR_ARGS (encoder), FR_VF (filters)
  local vf=""
  FR_VF=()
  if [[ $FRAME_FMT == webp ]] && ! have_enc libwebp; then
    warn "This ffmpeg build has no libwebp - using JPG."; FRAME_FMT=jpg
  fi
  case $FRAME_FMT in
    png)  FR_EXT=png;  FR_ARGS=(-c:v png -compression_level 3 -pix_fmt rgb24);;
    bmp)  FR_EXT=bmp;  FR_ARGS=(-c:v bmp -pix_fmt bgr24);;
    webp) FR_EXT=webp; FR_ARGS=(-c:v libwebp -quality $(( 101 - FRAME_Q * 3 )) -compression_level 2);;
    *)    FR_EXT=jpg;  FR_ARGS=(-c:v mjpeg -q:v "$FRAME_Q");;
  esac
  (( FRAME_STEP > 1 )) && vf="framestep=$FRAME_STEP"           # drop frames BEFORE scaling
  if (( FRAME_H > 0 )); then
    vf="${vf:+$vf,}scale='if(gt(iw,ih),-2,min($FRAME_H,iw))':'if(gt(iw,ih),min($FRAME_H,ih),-2)':flags=lanczos"
  fi
  [[ -n $vf ]] && FR_VF=(-vf "$vf")
  return 0
}

frames_options() {   # interactive: format / quality / which frames / size
  local c
  echo " 1) JPG (fast, small)   2) PNG (lossless)   3) BMP (raw, fastest)   4) WebP"
  c=$(ask "Image format (blank = keep: $FRAME_FMT)" "")
  case $c in 1) FRAME_FMT=jpg;; 2) FRAME_FMT=png;; 3) FRAME_FMT=bmp;; 4) FRAME_FMT=webp;; esac
  if [[ $FRAME_FMT == jpg || $FRAME_FMT == webp ]]; then
    FRAME_Q=$(ask_int "Quality (1 = best ... 31 = smallest)" 1 31 "$FRAME_Q")
  fi
  echo " 1) every frame   2) one frame in every N   3) keyframes only (very fast)"
  c=$(ask "Which frames (blank = keep: $(frame_step_label))" "")
  case $c in
    1) FRAME_STEP=1;;
    2) FRAME_STEP=$(ask_int "N" 2 1000 "$(( FRAME_STEP > 1 ? FRAME_STEP : 5 ))");;
    3) FRAME_STEP=0;;
  esac
  FRAME_H=$(ask_int "Max picture height in pixels (0 = original size)" 0 4320 "$FRAME_H")
}

move_dir() {   # $1 staged folder  $2 final folder (must not exist) -> 0 = moved completely
  local src=$1 dst=$2 total moved pid rc d1 d2 p
  d1=$(stat -c %d -- "$src" 2>/dev/null); d2=$(stat -c %d -- "$(dirname -- "$dst")" 2>/dev/null)
  if [[ -n $d1 && $d1 == "$d2" ]] && mv -- "$src" "$dst" 2>/dev/null; then return 0; fi   # same disk: instant
  mkdir -p -- "$dst" 2>/dev/null || return 1
  total=$(find "$src" -maxdepth 1 -type f | wc -l)
  find "$src" -maxdepth 1 -type f -print0 | xargs -0 -r -n 400 mv -t "$dst" 2>>"$LOG" &
  pid=$!
  if (( ! SIMPLE )) && [[ -t 1 ]]; then
    while kill -0 "$pid" 2>/dev/null; do
      moved=$(find "$dst" -maxdepth 1 -type f | wc -l)
      (( total > 0 )) && p=$(( moved * 100 / total )) || p=0
      ui_line "moving frames" "$p" "$moved/$total"
      sleep 0.3
    done
    printf '\r\033[K'
  fi
  wait_pid "$pid"; rc=$?
  moved=$(find "$dst" -maxdepth 1 -type f | wc -l)
  if (( rc == 0 && moved == total )); then rm -rf -- "$src"; return 0; fi
  return 1
}

extract_frames() {   # $1 video  $2 start  $3 end ("" = to the end, +N = N s after start)  $4 confirm 1|0  $5 parent folder
  local src s_in=$2 e_in=$3 confirm=${4:-1} parent=${5:-}
  local start end len fps est digits base fname out work stage="" n rc t0=$SECONDS d first
  local smp mid est_b=0 need free_d free_s c what fname_x
  local -a iopt=()
  src=$(readlink -f -- "$1")
  detect_ff_caps
  probe "$src" || return 1
  [[ -z $VC_NOSTAGE ]] && stage_root

  # ---- times
  if [[ -z $s_in ]]; then start=0
  elif ! start=$(to_sec "$s_in"); then err "Bad start time: $s_in  (use 90, 1:30 or 0:01:30.5)"; return 1; fi
  if [[ -z $e_in || ${e_in,,} == end ]]; then end=$DUR
  elif [[ $e_in == +* ]]; then
    d=$(to_sec "${e_in#+}") || { err "Bad end time: $e_in"; return 1; }
    end=$(awk -v a="$start" -v b="$d" 'BEGIN{ printf "%.3f", a + b }')
  else
    end=$(to_sec "$e_in") || { err "Bad end time: $e_in  (use 90, 1:30 or 0:01:30.5)"; return 1; }
  fi
  if ! awk -v s="$start" -v d="$DUR" 'BEGIN{ exit !(s < d) }'; then
    err "Start ($start s) is beyond the end of the video ($DUR s)."; return 1
  fi
  if awk -v e="$end" -v d="$DUR" 'BEGIN{ exit !(e > d) }'; then
    warn "End is after the video's end - using the end of the video."; end=$DUR
  fi
  len=$(awk -v a="$start" -v b="$end" 'BEGIN{ printf "%.3f", b - a }')
  if ! awk -v l="$len" 'BEGIN{ exit !(l > 0) }'; then err "End must be after start."; return 1; fi
  fps=$SRC_AFPS; awk -v f="$fps" 'BEGIN{ exit !(f + 0 > 0) }' || fps=$SRC_FPS

  base=$(basename -- "$src"); base=${base%.*}
  fmt_tag "$start"; fname="${base}_frames_${FMT_TAG}"
  fmt_tag "$end";   fname+="_to_${FMT_TAG}"
  [[ -n $parent ]] || parent=${OUTDIR:-$(dirname -- "$src")}
  mkdir -p -- "$parent" 2>/dev/null || { err "Cannot create/use folder: $parent"; return 1; }

  while true; do
    frames_prepare
    case $FRAME_STEP in 0) what="keyframes only";; 1) what="every frame";; *) what="one frame in every ${FRAME_STEP}";; esac
    if (( FRAME_STEP == 0 )); then
      est=$(awk -v l="$len" 'BEGIN{ n = int(l / 2 + 0.5); if (n < 1) n = 1; print n }')      # ~1 keyframe / 2 s
    else
      est=$(awk -v l="$len" -v f="$fps" -v k="$FRAME_STEP" 'BEGIN{ n = int(l * f / k + 0.5); if (n < 1) n = 1; print n }')
    fi
    digits=$(( ${#est} + 1 )); (( digits < 5 )) && digits=5
    case $FRAME_STEP in 1) fname_x="";; 0) fname_x="_keyframes";; *) fname_x="_every${FRAME_STEP}";; esac
    out=$(unique_dir "$parent" "${fname}${fname_x}")

    # ---- size estimate from ONE real sample frame (same format, size and quality)
    mid=$(awk -v a="$start" -v l="$len" 'BEGIN{ printf "%.3f", a + l / 2 }')
    smp="${STAGE_ROOT:-${TMPDIR:-/tmp}}/vcsample_$$_$RANDOM.$FR_EXT"
    mkdir -p "$CONF_DIR" 2>/dev/null; : > "$LOG"
    if ffmpeg -nostdin -hide_banner -loglevel error -y -ss "$mid" -i "$src" -map 0:v:0 -an -sn -dn \
         "${FR_VF[@]}" "${FR_ARGS[@]}" -frames:v 1 -update 1 "$smp" 2>>"$LOG" && [[ -s $smp ]]; then
      est_b=$(( $(fsize "$smp") * est ))
    else
      rm -f -- "$smp"; err "Cannot decode this video's picture. Last log lines:"; tail -n 4 "$LOG" >&2; return 1
    fi
    rm -f -- "$smp"
    need=$(( est_b + est_b / 10 + 4194304 ))
    free_d=$(free_bytes "$parent")

    printf '\n%s== Frame extractor ==%s\n' "$C_B" "$C_0"
    printf '  Video   : %s\n' "$(trunc "$(basename -- "$src")")"
    printf '  Range   : %s -> %s   (%s s)\n' "$(fmt_tc "$start")" "$(fmt_tc "$end")" "$len"
    printf '  Frames  : %s, about %s  (%s fps)\n' "$what" "$est" "$fps"
    printf '  Format  : %s, %s\n' "$(frame_fmt_label)" "$(frame_h_label)"
    printf '  Size    : about %s   (free space here: %s)\n' "$(human "$est_b")" "$(human "$free_d")"
    printf '  Folder  : %s\n' "$(pretty "$out")"
    if (( free_d > 0 && need > free_d )); then
      err "Not enough free space for these frames (need ~$(human "$need"))."
      (( confirm )) || return 1
    fi
    (( confirm )) || break
    printf '  y) start    o) options    l) change location    b) cancel\n'
    read -r -p "> " c || return 1
    case ${c,,} in
      y|"") break;;
      o) frames_options;;
      l) parent=$(ask "Create the folder inside" "$parent"); parent=${parent/#\~/$HOME}
         mkdir -p -- "$parent" 2>/dev/null || { warn "Cannot use that folder."; parent=${OUTDIR:-$(dirname -- "$src")}; };;
      b) return 1;;
    esac
  done

  # ---- build locally when there is room, otherwise write straight into place
  if [[ -n $STAGE_ROOT ]] && free_s=$(stage_free) && (( free_s > need + 104857600 )); then
    stage=$(mktemp -d "$STAGE_ROOT/frames.XXXXXX") || stage=""
  fi
  if [[ -n $stage ]]; then work=$stage; else mkdir -- "$out" || { err "Cannot create $out"; return 1; }; work=$out; fi
  CUR_TMPDIR=$work

  (( FRAME_STEP == 0 )) && iopt=(-skip_frame nokey)
  EDUR=$len
  run_ffmpeg "frames" 1 1 "${iopt[@]}" -ss "$start" -i "$src" -t "$len" -map 0:v:0 -an -sn -dn \
    "${FR_VF[@]}" "${FPSMODE_OPT[@]}" "${ENCTB_OPT[@]}" "${FR_ARGS[@]}" -start_number 1 "$work/frame_%0${digits}d.$FR_EXT"
  rc=$?
  n=$(find "$work" -maxdepth 1 -type f -name "frame_*.$FR_EXT" | wc -l)
  if (( rc != 0 || n == 0 )); then
    if (( rc == 255 )); then warn "Cancelled - nothing was saved."
    elif (( rc != 0 )); then err "Frame extraction failed (ffmpeg exit $rc). Last log lines:"; tail -n 6 "$LOG" | sed 's/^/    /' >&2
    else err "No frames found between those two times."; fi
    rm -rf -- "$work"; CUR_TMPDIR=""
    return 1
  fi
  if [[ -n $stage ]]; then
    if ! move_dir "$stage" "$out"; then
      err "Could not move the frames into $(pretty "$out") (destination full / not writable?)."
      CUR_TMPDIR=""; return 1
    fi
  fi
  CUR_TMPDIR=""
  printf -v first "frame_%0${digits}d.%s" 1 "$FR_EXT"
  ok "$n frames -> $(pretty "$out")"
  info "  $(human "$(du -sk -- "$out" 2>/dev/null | awk '{printf "%d", $1 * 1024}')") in $(fmt_time $(( SECONDS - t0 )))  |  first: $first"
  FRAMES_OUT=$out
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 60 termux-media-scan -r "$out" >/dev/null 2>&1 & }
  if (( confirm )) && is_tty; then yesno "Open the first frame?" n && open_file "$out/$first"; fi
  return 0
}

frames_flow() {   # $1 optional video - interactive front end
  local src=${1:-} s e
  if [[ -z $src ]]; then pick_target || return 1; src=$PICK_RESULT; fi
  probe "$src" || return 1
  printf '\n%s== Frame extractor ==%s\n' "$C_B" "$C_0"
  printf '  %s\n  length %s (%s s)  |  %s fps  |  %sx%s\n\n' "$(trunc "$(basename -- "$src")")" \
    "$(fmt_time "$DUR")" "$DUR" "$SRC_AFPS" "$SRC_W" "$SRC_H"
  info "Times: 90 | 1:30 | 0:01:30.5      End: blank = to the end,  +5 = 5 s after start"
  s=$(ask "Start" "0")
  e=$(ask "End  " "")
  extract_frames "$src" "$s" "$e" 1
}

# ======================================================== PRESET RACE (v2.3)
# Encodes the same short sample with every preset and prints the real speed,
# estimated size and estimated time on THIS device - so you pick the right
# preset from facts, not guesses.

quality_ssim() {   # $1 encoded sample -> SSIM_VAL (0..1, vs the SAME seconds of the source scaled to the same size)
  local f=$1 dim w h rf="" line
  SSIM_VAL=""
  dim=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=x -- "$f" 2>/dev/null | head -n1)
  [[ $dim =~ ^([0-9]+)x([0-9]+)$ ]] || return 1
  w=${BASH_REMATCH[1]}; h=${BASH_REMATCH[2]}
  if (( FPS > 0 )) && awk -v s="$SRC_FPS" -v t="$FPS" 'BEGIN{ exit !(s > t+0.5) }'; then rf="fps=$FPS,"; fi
  line=$(ffmpeg -nostdin -hide_banner -ss "$RACE_SSTART" -t "$RACE_SLEN" -i "$RACE_SRC" -i "$f" \
    -filter_complex "[0:v]${rf}scale=${w}:${h}:flags=bicubic,format=yuv420p[r];[1:v]format=yuv420p[d];[d][r]ssim" \
    -f null - 2>&1 | grep -o 'All:[0-9.]*' | tail -n1)
  SSIM_VAL=${line#All:}
  [[ $SSIM_VAL =~ ^[01](\.[0-9]+)?$ ]] || { SSIM_VAL=""; return 1; }
}
ssim_label() {   # rough human label for an SSIM value
  local v=$1 t
  [[ $v =~ ^0\.([0-9]{3,4}) ]] || { [[ $v == 1* ]] && echo "identical"; return 0; }
  t=${BASH_REMATCH[1]}; t=${t}0000; t=$(( 10#${t:0:4} ))
  if   (( t >= 9900 )); then echo "excellent"
  elif (( t >= 9700 )); then echo "very good"
  elif (( t >= 9400 )); then echo "good"
  elif (( t >= 9000 )); then echo "fair"
  else echo "visible loss"; fi
}
now_us() { if [[ -n ${EPOCHREALTIME-} ]]; then NOW_US=${EPOCHREALTIME/[.,]/}; else NOW_US=$(( SECONDS * 1000000 )); fi; }
race_setup() {   # $1 video -> RACE_* globals, settings snapshot, temp dir
  RACE_SRC=$1
  CROP_VF=""; AENC_NAME=aac; CT_SUBS=mov_text; CT_FMT=mp4; CT_FAST=1; CT_STAGE=1; CT_HVC=1
  probe "$RACE_SRC" || return 1
  detect_ff_caps
  RACE_SLEN=$(awk -v d="$DUR" -v L="$RACE_LEN" 'BEGIN{ printf "%.3f", (d > L + 2) ? L : d }')
  RACE_SSTART=$(awk -v d="$DUR" -v l="$RACE_SLEN" 'BEGIN{ s = (d - l) / 2; if (s < 0) s = 0; printf "%.3f", s }')
  secs_us "$RACE_SLEN"; RACE_SLEN_US=$SECS_US; (( RACE_SLEN_US < 1 )) && RACE_SLEN_US=1
  secs_us "$DUR"; RACE_FULL_US=$SECS_US
  RACE_SNAP=$(mktemp) || return 1
  write_settings "$RACE_SNAP"
  TMPD=$(mktemp -d) || { rm -f -- "$RACE_SNAP"; return 1; }
  mkdir -p "$CONF_DIR"; : > "$LOG"
  TARGET_MB=0
  calc_threads 1
  return 0
}
race_teardown() {   # restore settings, CPU pinning and thread budget
  freq_sample_stop
  rm -rf -- "$TMPD"; TMPD=""
  load_conf "$RACE_SNAP"; rm -f -- "$RACE_SNAP"
  if [[ -n $PIN_MASK ]]; then set_affinity "$PIN_MASK" >/dev/null 2>&1
  elif [[ -n $ORIG_MASK ]]; then set_affinity "$ORIG_MASK" >/dev/null 2>&1; fi
  calc_threads 1
}
race_encode() {   # one sample encode with the CURRENT settings -> R_RC, R_US (microseconds), R_SZ, file $R_TMP
  local br="" vf t0
  [[ $CODEC == hw* ]] && br=$VBR
  EDUR=$RACE_SLEN
  vf=$(build_vf); VFARG=(); [[ -n $vf ]] && VFARG=(-vf "$vf")
  build_aenc; build_venc single "$br"
  R_TMP="$TMPD/race_sample.mp4"; rm -f -- "$R_TMP"
  now_us; t0=$NOW_US
  ( cd "$TMPD" && SIMPLE=1 LOGF="$LOG" run_ffmpeg "" 1 1 -ss "$RACE_SSTART" -t "$RACE_SLEN" -i "$RACE_SRC" \
      -map 0:v:0 -map '0:a?' "${VFARG[@]}" "${VENC[@]}" "${AENC[@]}" -f mp4 "$R_TMP" )
  R_RC=$?
  now_us; R_US=$(( NOW_US - t0 )); (( R_US < 1 )) && R_US=1
  R_SZ=0
  if (( R_RC == 0 )) && [[ -s $R_TMP ]]; then R_SZ=$(fsize "$R_TMP"); else R_RC=1; fi
}
fmt_x100() { printf '%d.%02d' $(( $1 / 100 )) $(( $1 % 100 )); }

preset_race() {   # $1 optional video: every preset -> speed, size, time, quality
  local src=${1:-} p i bi=-1 bs=-1 bq=-1 spd est_sz est_t lab
  local -a names=() spds=() szs=() qs=() tms=()
  if [[ -z $src ]]; then pick_target || return 1; src=$PICK_RESULT; fi
  race_setup "$src" || return 1
  printf '\n%s== Preset race ==%s\n' "$C_B" "$C_0"
  info "${RACE_SLEN}s sample of $(trunc "$(basename -- "$src")") - measured on THIS device"
  info "CPU: ${PIN_NOTE:-all cores}$( (( THREADS_PER_JOB > 0 )) && echo ", $THREADS_PER_JOB thread(s)" )"
  printf '  %s%-9s %8s  %10s  %9s  %s%s\n' "$C_D" "preset" "speed" "est. size" "est. time" "quality (SSIM)" "$C_0"
  for p in turbo fast balanced quality small tiny social compat av1 web hardware; do
    apply_preset "$p" || continue
    TARGET_MB=0
    case $CODEC in
      hw*) have_enc "$(hw_encoder_name)" || continue;;
      av1) have_enc libsvtav1 || continue;;
      vp9) have_enc libvpx-vp9 || continue;;
    esac
    spin_start "preset $p"
    race_encode
    if (( R_RC == 0 )); then
      spd=$(( RACE_SLEN_US * 100 / R_US ))
      est_sz=$(( R_SZ * RACE_FULL_US / RACE_SLEN_US ))
      est_t=$(( RACE_FULL_US * R_US / RACE_SLEN_US / 1000000 ))
      SSIM_VAL=""
      if (( ! NOQUALITY )); then spin_set "" "measuring quality"; quality_ssim "$R_TMP"; fi
      spin_stop
      lab=""; [[ -n $SSIM_VAL ]] && lab="${SSIM_VAL:0:6} $(ssim_label "$SSIM_VAL")"
      printf '\r\033[K  %-9s %5s x  %10s  %9s  %s\n' "$p" "$(fmt_x100 "$spd")" "$(human "$est_sz")" "$(fmt_time "$est_t")" "${lab:--}"
      names+=("$p"); spds+=("$spd"); szs+=("$est_sz"); qs+=("${SSIM_VAL:-0}"); tms+=("$est_t")
    else
      spin_stop
      printf '\r\033[K  %-9s %sfailed (see log)%s\n' "$p" "$C_R" "$C_0"
    fi
    rm -f -- "$R_TMP"
  done
  race_teardown
  RACE_R_NAMES=("${names[@]}"); RACE_R_SPD=("${spds[@]}"); RACE_R_SZ=("${szs[@]}"); RACE_R_Q=("${qs[@]}"); RACE_R_TM=("${tms[@]}")
  if (( ${#names[@]} )); then
    for i in "${!names[@]}"; do
      (( bi < 0 || spds[i] > spds[bi] )) && bi=$i
      (( bs < 0 || szs[i] < szs[bs] )) && bs=$i
      if (( NOQUALITY == 0 )) && [[ ${qs[i]} != 0 ]]; then
        if (( bq < 0 )) || awk -v a="${qs[i]}" -v b="${qs[bq]}" 'BEGIN{ exit !(a > b) }'; then bq=$i; fi
      fi
    done
    printf '\n  %sFastest      :%s %s (%s x real time)\n' "$C_G" "$C_0" "${names[bi]}" "$(fmt_x100 "${spds[bi]}")"
    printf '  %sSmallest     :%s %s (~%s)\n' "$C_G" "$C_0" "${names[bs]}" "$(human "${szs[bs]}")"
    (( bq >= 0 )) && printf '  %sBest quality :%s %s (SSIM %s)\n' "$C_G" "$C_0" "${names[bq]}" "${qs[bq]:0:6}"
    info "  Speed/size are rough (+/-20%). Quality = how close the result is to the source scaled to the SAME size,"
    info "  so a small picture is not penalised for being small. Pick:  vc -y -p <preset> FILE"
  else
    err "No preset could be encoded - see the log: $(pretty "$LOG")"; return 1
  fi
  return 0
}

cores_race() {   # $1 optional video, $2 = "apply" -> switch to a clearly better setup without asking
  local src=${1:-} mode=${2:-} nb i r k best=0 cur=-1 gain n_all key runs=3 s
  local -a cn=() cm=() ct=() cs=() sp=() sum=()
  if [[ -z $src ]]; then pick_target || return 1; src=$PICK_RESULT; fi
  race_setup "$src" || return 1
  detect_cpu
  n_all=$CPU_N; (( n_all < 1 )) && n_all=$(nproc --all 2>/dev/null || echo 4)
  nb=$BIG_N; (( nb < 1 )) && nb=$(( n_all / 2 )); (( nb < 1 )) && nb=1
  # setups: name | affinity mask ("" = leave) | threads | settings to save "CORES|THREADS"
  cn+=("all cores, auto threads");  cm+=("${ORIG_MASK}"); ct+=(0);     cs+=("all|0")
  cn+=("all cores, $nb threads");   cm+=("${ORIG_MASK}"); ct+=("$nb"); cs+=("all|$nb")
  if (( CPU_HETERO )) && [[ -n $BIG_MASK ]] && find_taskset && [[ -n $ORIG_MASK ]]; then
    cn+=("big cores only ($BIG_LIST)"); cm+=("$BIG_MASK"); ct+=(0); cs+=("auto|0")
  fi
  # which setup is in use RIGHT NOW? (CORES/THREADS were snapshotted by race_setup)
  key="$CORES|$THREADS"
  for i in "${!cs[@]}"; do [[ ${cs[i]} == "$key" ]] && cur=$i; done
  if (( cur < 0 )) && [[ $key == "auto|0" ]]; then cur=0; fi     # auto on a phone without a big/little split = all cores
  printf '\n%s== CPU test ==%s\n' "$C_B" "$C_0"
  info "Same ${RACE_SLEN}s encode ($PRESET_NAME), each setup $runs times, interleaved so heat affects all equally"
  (( ${#cn[@]} < 3 )) && info "(no big/little split found or pinning unavailable: testing thread counts only)"
  for (( r = 1; r <= runs; r++ )); do
    for i in "${!cn[@]}"; do
      (( r == 1 && i == 0 )) && spin_start "CPU test"
      spin_set $(( ((r - 1) * ${#cn[@]} + i) * 100 / (runs * ${#cn[@]}) )) "run $r/$runs: ${cn[i]}"
      if [[ -n ${cm[i]} ]]; then set_affinity "${cm[i]}" >/dev/null 2>&1; fi
      if [[ ${cs[i]%%|*} == auto ]]; then THREADS_PER_JOB=$BIG_N; else THREADS_PER_JOB=${ct[i]}; fi
      race_encode
      if (( R_RC == 0 )); then sp[i*runs+r-1]=$(( RACE_SLEN_US * 100 / R_US )); else sp[i*runs+r-1]=0; fi
      rm -f -- "$R_TMP"
    done
  done
  spin_stop
  printf '\r\033[K'
  printf '  %s%-26s' "$C_D" "setup"; for (( r = 1; r <= runs; r++ )); do printf ' %7s' "run $r"; done; printf ' %9s%s\n' "average" "$C_0"
  for i in "${!cn[@]}"; do
    s=0; for (( r = 0; r < runs; r++ )); do s=$(( s + sp[i*runs+r] )); done
    sum[i]=$(( s / runs ))
    printf '  %-26s' "${cn[i]}"; for (( r = 0; r < runs; r++ )); do printf ' %6sx' "$(fmt_x100 "${sp[i*runs+r]}")"; done
    printf ' %8sx' "$(fmt_x100 "${sum[i]}")"; (( i == cur )) && printf '  <- in use now'; printf '\n'
    (( sum[i] > sum[best] )) && best=$i
  done
  race_teardown
  (( cur < 0 )) && cur=0
  if (( sum[cur] > 0 )); then gain=$(( (sum[best] - sum[cur]) * 100 / sum[cur] )); else gain=0; fi
  if (( best == cur || gain < 8 )); then
    printf '\n  %sResult:%s the setup in use ("%s") is as good as any here: gaps under 8%% are noise.\n' "$C_G" "$C_0" "${cn[cur]}"
  else
    printf '\n  %sBest:%s %s  (+%d%% vs the setup in use)\n' "$C_G" "$C_0" "${cn[best]}" "$gain"
    if [[ $mode == apply ]]; then
      CORES=${cs[best]%%|*}; THREADS=${cs[best]##*|}
      reapply_cores; ok "CPU setup switched to: ${cn[best]}"
    elif is_tty && yesno "Make this your default CPU setup?" n; then
      CORES=${cs[best]%%|*}; THREADS=${cs[best]##*|}
      save_settings; reapply_cores; ok "Saved (CORES=$CORES, THREADS=$THREADS)."
    fi
  fi
  info "  A phone may behave differently once it is hot - see the heat test (vc --stamina)."
  return 0
}

stamina_test() {   # $1 optional video: repeat one encode and watch speed, temperature, clock
  local src=${1:-} r=0 spd first=0 last=0 prev=0 t_start t0 el limit drop tmp0="" tmpN="" f0="" fN="" shown
  local -a all=()
  limit=${VC_STAMINA_SEC:-90}
  if [[ -z $src ]]; then pick_target || return 1; src=$PICK_RESULT; fi
  race_setup "$src" || return 1
  race_cpus
  printf '\n%s== Heat test ==%s\n' "$C_B" "$C_0"
  info "Repeats the same ${RACE_SLEN}s encode ($PRESET_NAME) for about ${limit}s. If speed keeps falling, the phone is throttling."
  info "CPU: ${PIN_NOTE:-all cores}$( (( THREADS_PER_JOB > 0 )) && echo ", $THREADS_PER_JOB thread(s)" )"
  read_temp; tmp0=$TEMP_C
  now_us; t_start=$NOW_US
  printf '  %s%-6s %6s %8s %7s  %s%s\n' "$C_D" "round" "time" "speed" "temp" "CPU clock (average)" "$C_0"
  while true; do
    r=$(( r + 1 ))
    spin_start "heat test: round $r"
    freq_sample_start
    race_encode
    freq_sample_stop
    read_temp
    now_us; el=$(( (NOW_US - t_start) / 1000000 ))
    spin_stop
    if (( R_RC != 0 )); then printf '\r\033[K  %sencode failed - see %s%s\n' "$C_R" "$(pretty "$LOG")" "$C_0"; break; fi
    spd=$(( RACE_SLEN_US * 100 / R_US )); all+=("$spd")
    (( r == 1 )) && { first=$spd; f0=$FREQ_AVG; }
    fN=$FREQ_AVG; tmpN=$TEMP_C
    printf '\r\033[K  %-6s %5ss %7sx %7s  %s\n' "$r" "$el" "$(fmt_x100 "$spd")" "${TEMP_C:+${TEMP_C}°C}" \
      "${FREQ_AVG:+${FREQ_AVG} MHz}"
    rm -f -- "$R_TMP"
    (( r >= 15 )) && break
    (( el >= limit && r >= 3 )) && break
  done
  race_teardown
  if [[ -z $tmp0 && -z $f0 ]]; then
    info "  (Android does not let Termux read temperature or CPU clock here - only the speed trend can be shown.)"
  fi
  (( ${#all[@]} >= 2 )) || return 0
  # compare the first round with the average of the last two (or last one)
  if (( ${#all[@]} >= 4 )); then last=$(( (all[-1] + all[-2]) / 2 )); else last=${all[-1]}; fi
  (( first > 0 )) && drop=$(( (first - last) * 100 / first )) || drop=0
  printf '\n'
  local proof=0
  if [[ -n $f0 && -n $fN ]] && (( fN * 100 < f0 * 90 )); then proof=1; fi          # clock fell >10%
  if [[ -n $tmp0 && -n $tmpN ]] && (( tmpN - tmp0 >= 5 )); then proof=1; fi          # got 5C hotter
  if   (( drop >= 20 && proof )); then printf '  %sThrottling:%s speed fell %d%% (%sx -> %sx) in %ss, and the clock/temperature confirm heat.\n' "$C_R" "$C_0" "$drop" "$(fmt_x100 "$first")" "$(fmt_x100 "$last")" "$el"
  elif (( drop >= 20 )); then printf '  %sBig slowdown:%s speed fell %d%% (%sx -> %sx) in %ss. Usually heat, but without a clock/temperature reading (or with another app busy) this cannot be proven.\n' "$C_R" "$C_0" "$drop" "$(fmt_x100 "$first")" "$(fmt_x100 "$last")" "$el"
  elif (( drop >= 8 ));  then printf '  %sMild slowdown:%s speed fell %d%% (%sx -> %sx) in %ss.\n' "$C_Y" "$C_0" "$drop" "$(fmt_x100 "$first")" "$(fmt_x100 "$last")" "$el"
  else printf '  %sStable:%s speed stayed within %d%% over %ss (%sx -> %sx).\n' "$C_G" "$C_0" "$(( drop < 0 ? -drop : drop ))" "$el" "$(fmt_x100 "$first")" "$(fmt_x100 "$last")"; fi
  if [[ -n $tmp0 && -n $tmpN ]]; then printf '  Temperature: %s°C -> %s°C\n' "$tmp0" "$tmpN"; fi
  if [[ -n $f0 && -n $fN ]]; then printf '  CPU clock  : %s MHz -> %s MHz\n' "$f0" "$fN"; fi
  if (( drop >= 8 )); then
    info "  What helps: take the case off, unplug the charger, keep Termux battery use on 'unrestricted',"
    info "  try the 'hardware' preset (it uses the video chip, not the CPU), or compress in smaller batches."
    if [[ -z $f0 ]]; then info "  (This phone hides the CPU clock, so heat vs. other causes cannot be separated here.)"; fi
  fi
  (( el < 60 )) && info "  Short test (${el}s): a long compress can heat the phone more. Run again right after for a hot-start comparison."
  return 0
}

race_all() {   # $1 optional video
  local src=${1:-}
  if [[ -z $src ]]; then pick_target || return 1; src=$PICK_RESULT; fi
  device_report
  preset_race "$src"
  cores_race "$src"
  stamina_test "$src"
}


# ================================================================ AUTO-TUNE (v2.5)
# One question ("what matters most?"), one test video. vc races every preset on
# it (speed, size, SSIM quality), tests the CPU setup, then picks and saves the
# best settings for THIS phone. Quality floors (SSIM): good 0.95, very good 0.97.
ssim_t10k() {   # "0.9712" -> 9712 ; unknown -> 0
  local v=$1 f
  if [[ $v =~ ^0\.([0-9]+)$ ]]; then f=${BASH_REMATCH[1]}0000; echo $(( 10#${f:0:4} ))
  elif [[ $v =~ ^1(\.0+)?$ ]]; then echo 10000
  else echo 0; fi
}
tune_pick() {   # $1 goal: speed | balanced | size | quality  -> TUNE_PICK, TUNE_WHY (uses RACE_R_* from preset_race)
  local g=$1 i n=${#RACE_R_NAMES[@]} best=-1 q floor=0 better note=""
  local -a Q=()
  TUNE_PICK=""; TUNE_WHY=""
  (( n > 0 )) || return 1
  case $g in speed|size) floor=9500;; balanced) floor=9700;; esac
  for (( i = 0; i < n; i++ )); do Q[i]=$(ssim_t10k "${RACE_R_Q[i]}"); done
  for (( i = 0; i < n; i++ )); do
    q=${Q[i]}
    if [[ $g != quality ]] && (( q < floor )); then continue; fi
    better=0
    if (( best < 0 )); then better=1
    else
      case $g in
        speed)    (( RACE_R_SPD[i] > RACE_R_SPD[best] )) && better=1;;
        size)     (( RACE_R_SZ[i] < RACE_R_SZ[best] )) && better=1;;
        balanced) (( RACE_R_TM[i] * RACE_R_SZ[i] < RACE_R_TM[best] * RACE_R_SZ[best] )) && better=1;;
        quality)  if (( q > Q[best] + 20 )); then better=1
                  elif (( q >= Q[best] - 20 && RACE_R_SPD[i] > RACE_R_SPD[best] )); then better=1; fi;;
      esac
    fi
    (( better )) && best=$i
  done
  if (( best < 0 )); then   # nothing reached the quality floor: take the best quality available
    for (( i = 0; i < n; i++ )); do (( best < 0 || Q[i] > Q[best] )) && best=$i; done
    note=" (no preset reached the quality target on this video, so this is the best available)"
  fi
  TUNE_PICK=${RACE_R_NAMES[best]}
  local sx; printf -v sx '%d.%02d' $(( RACE_R_SPD[best] / 100 )) $(( RACE_R_SPD[best] % 100 ))
  local sq="${RACE_R_Q[best]:0:6}"
  case $g in
    speed)    TUNE_WHY="the fastest preset that still reaches good quality (SSIM $sq)";;
    size)     TUNE_WHY="the smallest files that still reach good quality (SSIM $sq)";;
    balanced) TUNE_WHY="very good quality (SSIM $sq) for the least time x size";;
    quality)  TUNE_WHY="the highest quality measured (SSIM $sq)";;
  esac
  TUNE_WHY+="$note; ${sx}x real time, about $(human "${RACE_R_SZ[best]}") for this video"
  return 0
}

auto_tune() {   # $1 optional video
  local src=${1:-} goal=${TUNE_GOAL:-} c snap sv_noq=$NOQUALITY sv_len=$RACE_LEN interactive=0
  [[ -t 0 && -t 1 ]] && interactive=1
  if [[ -z $src ]]; then
    if (( ${#SELECTED[@]} == 1 )); then src=${SELECTED[0]}
    else pick_target || return 1; src=$PICK_RESULT; fi
  fi
  if [[ -z $goal ]]; then
    printf '\n%s== Auto-tune ==%s\n' "$C_B" "$C_0"
    echo "What matters most to you?"
    echo " 1) Speed       fastest, still good quality"
    echo " 2) Balanced    very good quality, as quick as possible  (recommended)"
    echo " 3) Small files smallest size, still good quality"
    echo " 4) Quality     best picture, slower"
    c=$(ask "Choose" "2")
    case $c in 1) goal=speed;; 3) goal=size;; 4) goal=quality;; *) goal=balanced;; esac
  fi
  snap=$(mktemp) || return 1; write_settings "$snap"
  info "vc will now test your phone with this video: $(trunc "$(basename -- "$src")")"
  info "About 3-5 minutes. Keep the screen on and do not use other heavy apps."
  wake_lock
  NOQUALITY=0; RACE_LEN=6
  if ! preset_race "$src"; then NOQUALITY=$sv_noq; RACE_LEN=$sv_len; wake_unlock; rm -f -- "$snap"; return 1; fi
  if ! tune_pick "$goal"; then err "No result to choose from."; NOQUALITY=$sv_noq; RACE_LEN=$sv_len; wake_unlock; rm -f -- "$snap"; return 1; fi
  printf '\n%s== Result ==%s\n' "$C_B" "$C_0"
  printf '  Goal   : %s\n  Preset : %s%s%s - %s\n' "$goal" "$C_G" "$TUNE_PICK" "$C_0" "$TUNE_WHY"
  apply_preset "$TUNE_PICK"
  detect_cpu
  if (( CPU_HETERO )) && [[ -n $BIG_MASK ]] && find_taskset; then
    info "Now testing the CPU setup (big cores vs all cores) with that preset..."
    cores_race "$src" apply
  fi
  NOQUALITY=$sv_noq; RACE_LEN=$sv_len
  wake_unlock
  printf '  CPU    : %s\n\n' "${PIN_NOTE:-all cores}"
  if (( interactive )) && ! yesno "Use these settings from now on?" y; then
    load_conf "$snap"; reapply_cores; rm -f -- "$snap"
    info "Nothing changed."
    return 0
  fi
  rm -f -- "$snap"
  save_settings
  mkdir -p "$CONF_DIR"; printf '%s goal=%s preset=%s cores=%s threads=%s\n' "$(date +%F)" "$goal" "$TUNE_PICK" "$CORES" "$THREADS" > "$CONF_DIR/autotune"
  ok "Saved. Preset: $TUNE_PICK   CPU: ${PIN_NOTE:-all cores}"
  info "Change any time: menu 3 (preset), 4 then 24 (CPU). Run auto-tune again with menu t."
  return 0
}
first_run_offer() {   # once: offer the automatic speed setup
  [[ -t 0 && -t 1 ]] || return 0
  [[ -f $CONF_DIR/autotune || -f $CONF_DIR/autotune_skip ]] && return 0
  local c
  clear_screen
  printf '%s== First-time speed setup ==%s\n\n' "$C_B" "$C_0"
  echo "vc can test YOUR phone now and choose the"
  echo "fastest settings automatically."
  echo "It needs one video to test with and takes"
  echo "about 3-5 minutes. Only done once."
  echo
  echo " y) Run it now (recommended)"
  echo " l) Later (ask again next time)"
  echo " n) Never ask again"
  c=$(ask "Choose" "y")
  case ${c,,} in
    y|"") auto_tune ""; pause;;
    n)    mkdir -p "$CONF_DIR"; : > "$CONF_DIR/autotune_skip";;
  esac
}
race_menu() {   # interactive "speed lab"
  local c src=""
  while true; do
    clear_screen
    ui_title "Speed lab"
    printf '  %sCPU: %s%s\n\n' "$C_D" "${PIN_NOTE:-all cores}" "$C_0"
    echo " 1) AUTO-TUNE      (finds and saves the best settings for you)"
    echo " 2) Preset race    (speed, size and quality of every preset)"
    echo " 3) CPU test       (all cores vs fewer threads vs big cores only)"
    echo " 4) Heat test      (does speed drop while it runs?)"
    echo " 5) Everything     (2 + 3 + 4, takes a few minutes)"
    echo " 6) CPU info       (core layout, pinning, sensors)"
    echo " b) Back"
    read -r -p "> " c || return
    case $c in
      1) auto_tune "${src}"; pause;;
      2|3|4|5)
        if [[ -z $src ]]; then pick_target || continue; src=$PICK_RESULT; fi
        case $c in 2) preset_race "$src";; 3) cores_race "$src";; 4) stamina_test "$src";; 5) race_all "$src";; esac
        pause;;
      6) device_report; pause;;
      b|B|"") return;;
    esac
  done
}
show_info() {
  (( ${#SELECTED[@]} )) || { warn "No videos selected."; return; }
  local f kb
  for f in "${SELECTED[@]}"; do
    probe "$f" || continue
    kb=$(awk -v s="$(fsize "$f")" -v d="$DUR" 'BEGIN{ printf "%d", s*8/d/1000 }')
    printf '\n%s%s%s\n' "$C_B" "$(trunc "$(basename -- "$f")")" "$C_0"
    printf '  Size      : %s   Duration: %s   Avg: %s kbps\n' "$(human "$(fsize "$f")")" "$(fmt_time "$DUR")" "$kb"
    printf '  Video     : %s %sx%s @ %s fps%s\n' "$SRC_VCODEC" "$SRC_W" "$SRC_H" "$SRC_FPS" "${SRC_VBR:+, ${SRC_VBR} kbps}"
    printf '  Audio     : %s%s\n' "${SRC_ACODEC:-none}" "${SRC_ABR:+, ${SRC_ABR} kbps}"
    printf '  Subtitles : %s track(s)\n' "$SRC_NSUBS"
  done
}
check_deps() {
  local c e fd
  echo
  for c in ffmpeg ffprobe awk; do
    if command -v "$c" >/dev/null 2>&1; then ok "$c found"; else err "$c missing"; fi
  done
  command -v ffmpeg >/dev/null 2>&1 && info "$(ffmpeg -version 2>/dev/null | head -n1)"
  for e in libx265 libx264 libsvtav1 libmp3lame aac hevc_mediacodec h264_mediacodec; do
    if have_enc "$e"; then ok "encoder: $e"; else warn "encoder missing: $e"; fi
  done
  for e in removelogo delogo tmedian sobel gblur alphamerge movie; do
    if have_filter "$e"; then ok "filter: $e"; else warn "filter missing: $e (the logo remover needs it)"; fi
  done
  fd=$(fonts_dir)
  if [[ -n $fd ]]; then ok "fonts directory (subtitle burn-in): $fd"; else warn "no fonts dir found - subtitle burn-in may fail"; fi
  for c in termux-wake-lock termux-media-scan; do
    if command -v "$c" >/dev/null 2>&1; then ok "optional: $c"; else info "optional (Termux tools): $c not available"; fi
  done
  if [[ -d $HOME/storage/shared ]]; then ok "shared storage access OK"; else warn "no storage access - run: termux-setup-storage"; fi
  setup_status all
  if (( ${#SETUP_MISSING[@]} )) && is_tty && yesno "Install the ${#SETUP_MISSING[@]} missing package(s) now (automatic)?" y; then setup_run all; fi
}

# ============================================================ AUTO-INSTALLER (v3.1)
tool_have() { command -v "$1" >/dev/null 2>&1; }
# group|command|package|what it is for|required(1/0)
SETUP_TABLE=(
  "core|ffmpeg|ffmpeg|the video engine (compress, repair, frames, everything)|1"
  "core|ffprobe|ffmpeg|reads video information|1"
  "core|awk|gawk|calculations in the progress bar and plans|1"
  "core|find|findutils|finds your videos|1"
  "w6w|openssl|openssl-tool|.w6w encryption|0"
  "w6w|xz|xz-utils|.w6w text compression|0"
  "w6w|tar|tar|.w6w container|0"
  "w6w|less|less|reading long text inside a .w6w|0"
  "perf|taskset|util-linux|pin work to the fast cores (optional speed-up)|0"
  "repair|MP4Box|gpac|extra repair for broken MP4 files|0"
  "repair|untrunc|untrunc|rebuild a cut-off MP4 from a healthy one (often not in the Termux repo)|0"
  "extras|termux-notification|termux-api|notifications, gallery refresh (also needs the Termux:API app)|0"
  "extras|termux-open|termux-tools|opens files with Android apps|0"
  "extras|file|file|recognises file types|0"
  "ai|git|git|downloads the AI engine source|0"
  "ai|cmake|cmake|builds the AI engine|0"
  "ai|make|make|builds the AI engine|0"
  "ai|clang++|clang|C++ compiler for the AI engine|0"
  "ai|curl|curl|downloads the AI models|0"
)
is_termux() { [[ ${PREFIX:-} == *com.termux* || -n ${TERMUX_VERSION:-} ]]; }

setup_status() {   # $1 group (all|core|w6w|perf|repair|extras) -> prints a table, SETUP_MISSING = packages still missing
  local g=${1:-all} row grp cmd pk why req missing=0 shown=""
  SETUP_MISSING=()
  printf '\n%s== Tools ==%s\n' "$C_B" "$C_0"
  for row in "${SETUP_TABLE[@]}"; do
    IFS='|' read -r grp cmd pk why req <<<"$row"
    [[ $g == all || $g == "$grp" ]] || continue
    [[ $g == all && $grp == ai ]] && continue          # the AI build tools are large: only on demand
    if tool_have "$cmd"; then
      printf '  %s✔%s %-18s %s%s%s\n' "$C_G" "$C_0" "$cmd" "$C_D" "$why" "$C_0"
    else
      printf '  %s%s%s %-18s %s%s  [pkg: %s]%s\n' "$( [[ $req == 1 ]] && echo "$C_R" || echo "$C_Y" )" "$( [[ $req == 1 ]] && echo ✘ || echo - )" "$C_0" "$cmd" "$C_D" "$why" "$pk" "$C_0"
      if [[ " ${SETUP_MISSING[*]-} " != *" $pk "* ]]; then SETUP_MISSING+=("$pk"); fi
    fi
  done
  return 0
}
pkg_install() {   # $1 package -> 0 installed, 1 failed, 2 not available in the repository
  local p=$1 out rc
  export DEBIAN_FRONTEND=noninteractive
  mkdir -p "$CONF_DIR" 2>/dev/null; SETUP_LOG=${SETUP_LOG:-$CONF_DIR/setup.log}
  if tool_have apt-get; then
    out=$(apt-get -y -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef install "$p" 2>&1); rc=$?
  elif tool_have pkg; then
    out=$(pkg install -y "$p" 2>&1); rc=$?
  else
    return 1
  fi
  printf '== install %s (rc=%s)\n%s\n' "$p" "$rc" "$out" >> "$SETUP_LOG" 2>/dev/null
  (( rc == 0 )) && return 0
  grep -qiE 'unable to locate package|has no installation candidate|no packages found' <<<"$out" && return 2
  return 1
}
pkg_refresh() {   # update the package lists once (failure is not fatal)
  local out rc
  if tool_have apt-get; then out=$(apt-get -y update 2>&1); rc=$?
  elif tool_have pkg; then out=$(pkg update -y 2>&1); rc=$?
  else return 1; fi
  printf '== update (rc=%s)\n%s\n' "$rc" "$out" >> "${SETUP_LOG:-/dev/null}" 2>/dev/null
  return $rc
}
setup_storage() {   # shared-storage permission (Android shows a dialog the first time)
  [[ -d $HOME/storage/shared ]] && return 0
  tool_have termux-setup-storage || return 0
  info "Allow storage access in the Android dialog that appears ..."
  termux-setup-storage
  local i
  for (( i = 0; i < 20; i++ )); do [[ -d $HOME/storage/shared ]] && { ok "Storage access granted."; return 0; }; sleep 1; done
  warn "Storage permission not seen yet. Accept the Android dialog, then run: vc --setup"
  return 0
}
setup_run() {   # $1 group -> installs what is missing; never stops on optional failures. rc 1 only if a CORE tool is still missing
  local g=${1:-all} pk i=0 n res fail=0 core_bad=0 row grp cmd p2 why req
  local -a todo=() failed=() absent=()
  mkdir -p "$CONF_DIR" 2>/dev/null; SETUP_LOG=$CONF_DIR/setup.log
  [[ -s $SETUP_LOG ]] && mv -f -- "$SETUP_LOG" "$SETUP_LOG.old"
  : > "$SETUP_LOG"
  if ! is_termux && ! tool_have pkg && [[ $(id -u 2>/dev/null) != 0 ]]; then
    warn "Not running in Termux and not root - install these yourself with your package manager:"
    setup_status "$g"; printf '  packages: %s\n' "${SETUP_MISSING[*]:-none}"; return 1
  fi
  setup_status "$g"
  todo=("${SETUP_MISSING[@]}")
  if (( ${#todo[@]} == 0 )); then ok "Everything for '$g' is already installed."; setup_storage; return 0; fi
  info "Installing ${#todo[@]} package(s): ${todo[*]}   (log: $(pretty "$SETUP_LOG"))"
  if ! ui_task "package lists" "$SETUP_LOG" - pkg_refresh; then
    warn "Could not refresh the package lists (internet? try again, or run: termux-change-repo). Trying to install anyway ..."
  fi
  n=${#todo[@]}
  for pk in "${todo[@]}"; do
    i=$(( i + 1 ))
    ui_task "$i/$n $pk" "$SETUP_LOG" - pkg_install "$pk"; res=$?
    if (( res == 1 )); then            # one more try after refreshing (flaky mirrors are common)
      pkg_refresh >/dev/null 2>&1; ui_task "$i/$n $pk (again)" "$SETUP_LOG" - pkg_install "$pk"; res=$?
    fi
    case $res in
      0) ;;
      2) warn "  $pk is not in this repository."; absent+=("$pk");;
      *) failed+=("$pk");;
    esac
  done
  hash -r 2>/dev/null
  setup_status "$g"
  for row in "${SETUP_TABLE[@]}"; do
    IFS='|' read -r grp cmd p2 why req <<<"$row"
    [[ $g == all || $g == "$grp" ]] || continue
    [[ $req == 1 ]] && ! tool_have "$cmd" && core_bad=1       # (no AI tool is "required")
  done
  (( ${#absent[@]} )) && info "Not available for this phone's repository: ${absent[*]} (optional - vc works without)."
  (( ${#failed[@]} )) && warn "Could not install: ${failed[*]}  - see $(pretty "$SETUP_LOG"). Check your connection and run: vc --setup"
  setup_storage
  if [[ $g == all || $g == extras ]] && tool_have termux-notification && ! timeout 6 termux-battery-status >/dev/null 2>&1; then
    info "termux-api is installed, but the Termux:API Android app is needed too (F-Droid / GitHub). Notifications work after you install it."
  fi
  if (( core_bad )); then err "A required tool is still missing."; return 1; fi
  ok "Setup finished."
  return 0
}
ensure_tool() {   # $1 command $2 package $3 what it is for -> 0 when available (offers to install it on the spot)
  tool_have "$1" && return 0
  if [[ -t 0 && -t 1 ]]; then
    warn "'$1' is needed for $3 and is not installed (package: $2)."
    if yesno "Install it now?" y; then
      pkg_refresh >/dev/null 2>&1; pkg_install "$2"; hash -r 2>/dev/null
      tool_have "$1" && { ok "Installed $2."; return 0; }
      err "Could not install $2 (see: vc --setup)."
    fi
    return 1
  fi
  err "'$1' is missing (package: $2). Install it with:  vc --setup"
  return 1
}
do_setup() {   # $1 group: all (default) | core | w6w | perf | repair | extras
  setup_run "${1:-all}"
}
do_install() {
  local dest="${PREFIX:-/usr/local}/bin/vc"
  cp -f -- "${BASH_SOURCE[0]}" "$dest" && chmod +x "$dest" && ok "Installed by $CREATOR. Run it with:  vc" || err "Install failed ($dest)"
}

# ---------------------------------------------------------------- settings ---
set_codec() {
  local c old=$CODEC maxc
  echo " 1) x265  H.265/HEVC   - smallest files (default)"
  echo " 2) x264  H.264/AVC    - plays everywhere, ~40% bigger"
  echo " 3) hw265 hardware H.265 (MediaCodec) - fast, experimental"
  echo " 4) hw264 hardware H.264 (MediaCodec) - fast, experimental"
  echo " 5) av1   AV1 (SVT-AV1) - next-gen, ~30% smaller, needs a modern player"
  echo " 6) vp9   VP9 (libvpx) - WebM / web browsers, ~25% smaller than H.264"
  c=$(ask "Choose" "")
  case $c in 1) CODEC=x265;; 2) CODEC=x264;; 3) CODEC=hw265;; 4) CODEC=hw264;; 5) CODEC=av1;; 6) CODEC=vp9;; *) return;; esac
  if [[ $CODEC == vp9 ]] && ! have_enc libvpx-vp9; then
    warn "This ffmpeg build has no libvpx-vp9. Keeping $old."; CODEC=$old; return
  fi
  if [[ $CODEC == hw* ]] && ! have_enc "$(hw_encoder_name)"; then
    warn "This ffmpeg build has no $(hw_encoder_name). Keeping $old."; CODEC=$old; return
  fi
  if [[ $CODEC == av1 ]] && ! have_enc libsvtav1; then
    warn "This ffmpeg build has no libsvtav1. Keeping $old."; CODEC=$old; return
  fi
  if   [[ $old == x265 && $CODEC == x264 ]]; then CRF=$(( CRF - 5 ))
  elif [[ $old == x264 && $CODEC == x265 ]]; then CRF=$(( CRF + 5 ))
  elif [[ $old == x265 && $CODEC == av1 ]];  then CRF=$(( CRF + 8 ))
  elif [[ $old == av1 && $CODEC == x265 ]];  then CRF=$(( CRF - 8 ))
  elif [[ $old == x264 && $CODEC == av1 ]];  then CRF=$(( CRF + 13 ))
  elif [[ $old == av1 && $CODEC == x264 ]];  then CRF=$(( CRF - 13 ))
  elif [[ $old == x265 && $CODEC == vp9 ]];  then CRF=$(( CRF + 7 ))
  elif [[ $old == x264 && $CODEC == vp9 ]];  then CRF=$(( CRF + 8 ))
  elif [[ $old == vp9 && $CODEC == x265 ]];  then CRF=$(( CRF - 7 ))
  elif [[ $old == vp9 && $CODEC == x264 ]];  then CRF=$(( CRF - 8 )); fi
  maxc=51; [[ $CODEC == av1 ]] && maxc=60; [[ $CODEC == vp9 ]] && maxc=63
  (( CRF < 0 )) && CRF=0; (( CRF > maxc )) && CRF=$maxc
  PRESET_NAME=custom
}
set_mode() {
  local c def
  echo " 1) Constant quality (CRF / bitrate) - best quality per MB"
  echo " 2) Target file size (two-pass)      - e.g. 'under 100 MB'"
  c=$(ask "Choose" "")
  case $c in
    1) TARGET_MB=0
       if [[ $CODEC == hw* ]]; then VBR=$(ask_int "Video bitrate in kbps" 100 30000 "$VBR")
       else info "x265: 22 high / 26 balanced / 30 small   |   x264: 18 / 23 / 27   |   av1: 30-40"
            CRF=$(ask_int "CRF" 0 60 "$CRF"); fi;;
    2) def=$TARGET_MB; (( def > 0 )) || def=95
       TARGET_MB=$(ask_int "Target size in MB" 1 20000 "$def");;
    *) return;;
  esac
  PRESET_NAME=custom
}
set_res() {
  local c
  echo " 1) keep original  2) 1080p  3) 720p  4) 576p  5) 480p  6) 360p  7) 240p  8) custom"
  c=$(ask "Choose" "")
  case $c in
    1) HEIGHT=0;; 2) HEIGHT=1080;; 3) HEIGHT=720;; 4) HEIGHT=576;; 5) HEIGHT=480;; 6) HEIGHT=360;; 7) HEIGHT=240;;
    8) HEIGHT=$(ask_int "Max short side in pixels" 100 4320 720);;
    *) return;;
  esac
  PRESET_NAME=custom
}
set_fps() {
  local c
  echo " 1) keep original  2) 60  3) 30  4) 24  5) 15  6) custom"
  c=$(ask "Choose" "")
  case $c in
    1) FPS=0;; 2) FPS=60;; 3) FPS=30;; 4) FPS=24;; 5) FPS=15;;
    6) FPS=$(ask_int "Max frame rate" 5 120 30);;
    *) return;;
  esac
  PRESET_NAME=custom
}
set_speed() {
  local c list=(ultrafast superfast veryfast faster fast medium slow slower veryslow) i
  info "Slower = smaller file / better quality at the same CRF, but takes longer."
  for i in "${!list[@]}"; do printf ' %d) %s\n' $(( i + 1 )) "${list[i]}"; done
  c=$(ask "Choose" "")
  if [[ $c =~ ^[1-9]$ ]] && (( c <= ${#list[@]} )); then SPEED=${list[c-1]}; PRESET_NAME=custom; fi
}
set_audio() {
  local c
  echo " 1) AAC 128k  2) AAC 96k  3) AAC 64k  4) AAC 48k (voice)  5) copy  6) remove audio  7) custom kbps"
  c=$(ask "Choose" "")
  case $c in
    1) AUDIO=aac; ABR=128;; 2) AUDIO=aac; ABR=96;; 3) AUDIO=aac; ABR=64;; 4) AUDIO=aac; ABR=48;;
    5) AUDIO=copy;; 6) AUDIO=none;;
    7) AUDIO=aac; ABR=$(ask_int "AAC bitrate in kbps" 16 320 96);;
    *) return;;
  esac
  PRESET_NAME=custom
}
set_denoise() {
  local c
  echo " 1) off  2) light  3) medium  4) strong   (denoise makes noisy/dark footage compress much smaller)"
  c=$(ask "Choose" "")
  case $c in 1) DENOISE=0;; 2) DENOISE=1;; 3) DENOISE=2;; 4) DENOISE=3;; *) return;; esac
  PRESET_NAME=custom
}
set_trim() {
  local s e
  info "Times: seconds (90), mm:ss (1:30) or hh:mm:ss. Leave blank to clear."
  s=$(ask "Start" ""); e=$(ask "End  " "")
  TRIM_START=""; TRIM_END=""
  if [[ -n $s ]]; then TRIM_START=$(to_sec "$s") || { err "Invalid start time."; TRIM_START=""; }; fi
  if [[ -n $e ]]; then TRIM_END=$(to_sec "$e")   || { err "Invalid end time.";   TRIM_END="";   }; fi
  if [[ -n $TRIM_START && -n $TRIM_END ]] && ! awk -v a="$TRIM_START" -v b="$TRIM_END" 'BEGIN{ exit !(b > a) }'; then
    err "End must be after start."; TRIM_START=""; TRIM_END=""
  fi
}
set_outdir() {
  local c s="$HOME/storage/shared" p
  echo " 1) same folder as source"
  echo " 2) /sdcard/Movies/VidCompress"
  echo " 3) /sdcard/Download/VidCompress"
  echo " 4) custom path"
  c=$(ask "Choose" "")
  case $c in
    1) OUTDIR="";;
    2) OUTDIR="$s/Movies/VidCompress";;
    3) OUTDIR="$s/Download/VidCompress";;
    4) p=$(ask "Folder path" ""); p=${p/#\~/$HOME}; [[ -n $p ]] && OUTDIR=$p;;
  esac
}
set_suffix() { SUFFIX=$(ask "Filename suffix" "$SUFFIX"); SUFFIX=${SUFFIX//\//_}; }
set_parallel() { PARALLEL_JOBS=$(ask_int "Parallel jobs (1 = one file at a time)" 1 8 "$PARALLEL_JOBS"); }
set_format() {
  local c
  echo " 1) MP4  - most compatible (soft subtitles)"
  echo " 2) MKV  - keeps any subtitles, many streams"
  echo " 3) WebM - for websites (VP9/AV1 + Opus: vc switches the codec)"
  echo " 4) MOV  - Apple / editing tools (like MP4)"
  echo " 5) AVI  - old players (H.264 + MP3, no subtitles)"
  echo " 6) TS   - broadcast / some TVs (no subtitles)"
  c=$(ask "Choose" "")
  case $c in 1) OUT_EXT=mp4;; 2) OUT_EXT=mkv;; 3) OUT_EXT=webm;; 4) OUT_EXT=mov;; 5) OUT_EXT=avi;; 6) OUT_EXT=ts;; esac
}
set_submode() {
  local c
  echo " 1) off   2) embed matching .srt as soft subtitle (default)   3) burn .srt into the picture"
  c=$(ask "Choose" "")
  case $c in 1) SUB_MODE=off;; 2) SUB_MODE=soft;; 3) SUB_MODE=burn;; esac
}
set_sublang() { SUB_LANG=$(ask "Language code for embedded subtitles (fa, en, ...)" "$SUB_LANG"); }
set_substyle() {
  local c
  echo " 1) small white   2) medium white   3) medium yellow   4) large white"
  c=$(ask "Choose" "2")
  case $c in
    1) SUB_SIZE=18; SUB_COLOR="&H00FFFFFF";;
    3) SUB_SIZE=24; SUB_COLOR="&H0000FFFF";;
    4) SUB_SIZE=32; SUB_COLOR="&H00FFFFFF";;
    *) SUB_SIZE=24; SUB_COLOR="&H00FFFFFF";;
  esac
}
set_finish() {
  local c
  echo " 1) Results menu (open output / compare / side-by-side video)"
  echo " 2) Summary only"
  echo " 3) Summary + open first output in the player"
  c=$(ask "Choose" "1")
  case $c in 2) FINISH_ACTION=summary;; 3) FINISH_ACTION=open;; *) FINISH_ACTION=menu;; esac
}

settings_menu() {
  local c
  while true; do
    clear_screen
    ui_title "Advanced settings" "base: $PRESET_NAME"
    printf '  1) Video codec      %s\n'  "$(codec_label)"
    printf '  2) Quality mode     %s\n'  "$(mode_label)"
    printf '  3) Max resolution   %s\n'  "$(res_label)"
    printf '  4) Max frame rate   %s\n'  "$(fps_label)"
    printf '  5) Encoder speed    %s\n'  "$SPEED"
    printf '  6) Audio            %s\n'  "$(audio_label)"
    printf '  7) Denoise          %s\n'  "$(denoise_label)"
    printf '  8) Trim             %s\n'  "$(trim_label)"
    printf '  9) Output folder    %s\n'  "$(out_label)"
    printf ' 10) Filename suffix  %s\n'  "$SUFFIX"
    printf ' 11) Strip metadata   %s\n'  "$(yn_label "$STRIP_META")"
    printf ' 12) Delete originals %s  (only after a verified result)\n' "$(yn_label "$DELETE_ORIG")"
    printf ' 13) Parallel jobs    %s  (batch speed)\n' "$PARALLEL_JOBS"
    printf ' 14) Output format    %s\n'  "$OUT_EXT"
    printf ' 15) Keep subtitles   %s  (existing subtitle tracks)\n' "$(yn_label "$KEEP_SUBS")"
    printf ' 16) Subtitle mode    %s\n'  "$(sub_mode_label)"
    printf ' 17) Subtitle file    %s\n'  "${SUB_FILE:-auto-find}"
    printf ' 18) Subtitle style   %s  (burn-in)\n' "$(sub_style_label)"
    printf ' 19) Subtitle lang    %s\n'  "$SUB_LANG"
    printf ' 20) After finishing  %s\n'  "$(finish_label)"
    printf ' 21) Resume mode      %s  (skip files that already have a finished output)\n' "$(yn_label "$SKIP_DONE")"
    printf ' 22) Frame extractor  %s, %s, %s\n' "$(frame_fmt_label)" "$(frame_step_label)" "$(frame_h_label)"
    printf ' 23) Downscaler       %s\n' "$( [[ $SCALER == lanczos ]] && echo "Lanczos (sharper, files ~5% bigger)" || echo "bicubic (default)" )"
    printf ' 26) Deinterlace      %s  (DVD / TV recordings)\n' "$(yn_label "$DEINT")"
    printf ' 27) Auto-crop bars   %s  (removes black bars: smaller files)\n' "$(yn_label "$AUTOCROP")"
    printf ' 24) CPU cores        %s  [now: %s]\n' "$CORES" "${PIN_NOTE:-all cores}"
    printf ' 25) Encoder threads  %s\n' "$( (( THREADS > 0 )) && echo "$THREADS (fixed)" || echo "auto" )"
    printf '\n  s) save as default     b) back\n'
    read -r -p "Edit: " c || exit 0
    case $c in
      1) set_codec;; 2) set_mode;; 3) set_res;; 4) set_fps;; 5) set_speed;; 6) set_audio;;
      7) set_denoise;; 8) set_trim;; 9) set_outdir;; 10) set_suffix;;
      11) STRIP_META=$(( 1 - STRIP_META ));;
      12) if (( DELETE_ORIG )); then DELETE_ORIG=0
          else warn "Originals will be DELETED after successful compression (not for trimmed clips)."
               yesno "Enable?" n && DELETE_ORIG=1; fi;;
      13) set_parallel;;
      14) set_format;;
      15) KEEP_SUBS=$(( 1 - KEEP_SUBS ));;
      16) set_submode;;
      17) set_subfile;;
      18) set_substyle;;
      19) set_sublang;;
      20) set_finish;;
      21) SKIP_DONE=$(( 1 - SKIP_DONE ));;
      22) frames_options;;
      23) if [[ $SCALER == lanczos ]]; then SCALER=bicubic; else SCALER=lanczos; fi; PRESET_NAME=custom;;
      26) DEINT=$(( 1 - DEINT ));;
      27) AUTOCROP=$(( 1 - AUTOCROP ));;
      24) detect_cpu
          [[ -n $CPU_TOPO ]] && info "Layout: $CPU_TOPO"
          echo " 1) auto  (only the fast cores - test with the CPU test first)"
          echo " 2) all cores (default)"
          echo " 3) custom list, e.g. 4-7"
          c=$(ask "Choose" "2")
          case $c in
            1) CORES=auto;;
            2) CORES=all;;
            3) c=$(ask "Core list" "${BIG_LIST:-4-7}")
               if mask_of_list "$c"; then CORES=$c; else err "Use numbers like 4-7 or 0,2,4."; sleep 1; fi;;
          esac
          reapply_cores; info "CPU: $PIN_NOTE"; sleep 1;;
      25) THREADS=$(ask_int "Encoder threads in total (0 = auto)" 0 128 "$THREADS"); calc_threads 1;;
      s|S) save_settings; ok "Saved as default."; sleep 1;;
      b|B|"") return;;
    esac
  done
}

preset_menu() {
  local p i=0 c names=()
  clear_screen
  ui_title "Presets"
  for p in $PRESET_LIST; do
    i=$(( i + 1 )); names+=("$p")
    printf ' %2d) %-9s %s\n' "$i" "$p" "$(trunc "$(preset_desc "$p")")"
  done
  echo
  c=$(ask "Choose (blank = back)" "")
  if [[ $c =~ ^[0-9]+$ ]] && (( c >= 1 && c <= ${#names[@]} )); then
    apply_preset "${names[c-1]}" || { err "Unknown preset."; return; }
    ok "Preset '${names[c-1]}' applied."
    if (( TARGET_MB > 0 )); then
      TARGET_MB=$(ask_int "Target size in MB" 1 20000 "$TARGET_MB")
    fi
    sleep 1
  fi
}

profile_menu() {
  local c n files=() i f
  while true; do
    clear_screen
    ui_title "Profiles"
    mapfile -t files < <(find "$PROF_DIR" -maxdepth 1 -name '*.conf' -printf '%f\n' 2>/dev/null | sort)
    if (( ${#files[@]} == 0 )); then echo "  (no saved profiles)"; fi
    for i in "${!files[@]}"; do printf ' %d) %s\n' $(( i + 1 )) "${files[i]%.conf}"; done
    printf '\n  s) save current settings as a profile   d) delete one   b) back\n'
    read -r -p "Load number / option: " c || exit 0
    case $c in
      s|S) n=$(ask "Profile name" ""); n=${n//[^A-Za-z0-9_-]/}
           if [[ -n $n ]]; then mkdir -p "$PROF_DIR"; write_settings "$PROF_DIR/$n.conf"; ok "Saved profile '$n'."; sleep 1; else err "Invalid name."; fi;;
      d|D) n=$(ask "Number to delete" "")
           if [[ $n =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#files[@]} )); then rm -f "$PROF_DIR/${files[n-1]}"; ok "Deleted."; fi;;
      b|B|"") return;;
      *[!0-9]*) ;;
      *) if (( c >= 1 && c <= ${#files[@]} )); then load_conf "$PROF_DIR/${files[c-1]}"; ok "Loaded '${files[c-1]%.conf}'."; sleep 1; return; fi;;
    esac
  done
}

tools_menu() {
  local c
  while true; do
    clear_screen
    ui_title "Tools"
    ui_sec "INSPECT"
    ui_items "1|Video info" "2|Size test" "10|Last log" "7|Check setup"
    ui_sec "CREATE"
    ui_items "3|Subtitles" "4|Make GIF" "5|Get audio" "6|Thumbnails" "11|Get frames" "12|Speed lab"
    ui_sec "IMPROVE"
    ui_items "13|Remove logo" "14|Stabilize" "15|Enhance"
    ui_sec "SETUP"
    ui_items "8|Install all" "9|Install 'vc'" "b|Back"
    ui_read c || exit 0
    case $c in
      1) need_queue && { run_on_picked "Video info" show_info; pause; };;
      2) estimate_size; pause;;
      3) sub_studio;;
      4) tool_on_queue make_gif "Make GIF"; pause;;
      5) tool_on_queue extract_audio "Extract audio"; pause;;
      6) tool_on_queue make_thumb "Thumbnail"; pause;;
      7) check_deps; pause;;
      8) do_setup all; pause;;
      9) do_install; pause;;
      10) if [[ -s $LOG ]]; then tail -n 40 "$LOG"; else echo "(log is empty)"; fi; pause;;
      11) frames_flow; pause;;
      12) race_menu;;
      13) tool_on_queue logo_tool_one "Remove logo"; pause;;
      14) tool_on_queue fs_tool_one "Frame stabilizer"; pause;;
      15) tool_on_queue enh_tool_one "Enhance"; pause;;
      b|B|"") return;;
      *) ui_bad "$c";;
    esac
  done
}

# ====================================================================== UI (v3.9)
ui_width() { [[ -n $TERM_COLS ]] || refresh_cols; UI_W=$TERM_COLS; (( UI_W > 56 )) && UI_W=56; (( UI_W < 24 )) && UI_W=24; }
ui_rule()  { local l; ui_width; printf -v l '%*s' $(( UI_W - 2 )) ''; printf ' %s%s%s\n' "$C_D" "${l// /─}" "$C_0"; }
ui_title() {   # $1 title  [$2 dim subtitle]
  ui_rule; printf '  %s%s%s\n' "$C_B$C_C" "$1" "$C_0"
  [[ -n ${2:-} ]] && printf '  %s%s%s\n' "$C_D" "$2" "$C_0"
  ui_rule
}
ui_sec()   { printf '\n %s%s%s\n' "$C_D" "$1" "$C_0"; }
ui_items() {   # "key|label" ... : two columns when the screen is wide enough, else one
  local it cols=1 i=0 key label pad
  ui_width; (( UI_W >= 36 )) && cols=2
  pad=$(( (UI_W - 2) / cols - 5 ))
  for it in "$@"; do
    key=${it%%|*}; label=${it#*|}; i=$(( i + 1 ))
    printf '  %s%2s%s %-*s' "$C_G$C_B" "$key" "$C_0" "$pad" "${label:0:pad}"
    (( i % cols == 0 )) && printf '\n'
  done
  (( i % cols == 0 )) || printf '\n'
}
ui_read()  { printf '\n'; read -r -p " > " "$1"; }
ui_bad()   { [[ -n $1 ]] && { warn "No menu item '$1'."; sleep 1; }; return 0; }

ai_menu() {
  local c m d
  while true; do
    clear_screen
    ui_title "AI center" "Real-ESRGAN on the CPU · model: $AI_MODEL"
    ai_status short
    ui_items "1|Enhance" "2|Model" "3|Install" "4|Delete AI" "b|Back"
    ui_read c || return
    case $c in
      1) ENH_TOOL_MODE=6; tool_on_queue enh_tool_one "AI enhance"; ENH_TOOL_MODE=""; pause;;
      2) ui_items "1|lite" "2|standard" "3|art"
         ui_read m || continue
         case $m in 1) AI_MODEL=lite;; 2) AI_MODEL=standard;; 3) AI_MODEL=art;; *) ui_bad "$m"; continue;; esac
         save_one AI_MODEL; ok "Model saved: $AI_MODEL"; sleep 1;;
      3) mkdir -p "$CONF_DIR"; : > "$LOG"; ai_install "$AI_MODEL"; pause;;
      4) d=$(ai_dir)
         if [[ -d $d ]] && yesno "Delete the engine and all models ($d)?" n; then rm -rf -- "$d"; ok "Deleted."; sleep 1; fi;;
      b|B|"") return;;
      *) ui_bad "$c";;
    esac
  done
}

# ====================================================================== LOG CENTER (v3.9.2)
REPORT_FILE=""; REPORT_SAVED=""
log_files() {   # the logs that exist, newest first
  local d f have=(); d=$(ai_dir)
  for f in "$d/install.log" "$d/link.log" "$LOG" "$CONF_DIR/setup.log" "$CONF_DIR/selftest.log" "$JOURNAL"; do [[ -s $f ]] && have+=("$f"); done
  (( ${#have[@]} )) && ls -t -- "${have[@]}"
}
vc_report() {   # -> REPORT_FILE : everything needed to understand a problem, most important first
  local d f t tl='~'
  mkdir -p "$CONF_DIR/logs"; REPORT_FILE=$CONF_DIR/logs/report.txt; d=$(ai_dir)
  detect_ff_caps
  {
    echo "=== VidCompress report ==="
    printf 'vc %s | script %s | %(%F %T)T\n' "$VERSION" "$(sha256sum -- "$SELF" 2>/dev/null | cut -c1-12)" -1
    printf 'device: %s %s | Android %s | %s\n' "$(getprop ro.product.manufacturer)" "$(getprop ro.product.model)" "$(getprop ro.build.version.release)" "$(uname -m)"
    printf 'ffmpeg %s | RAM available %s MB | free space %s\n' "${FF_VER:-?}" "$(awk '/^MemAvailable:/ { printf "%d", $2/1024 }' /proc/meminfo)" "$(human "$(free_bytes "$HOME")")"
    for t in git cmake make clang; do command -v "$t" >/dev/null && "$t" --version | head -n1 || echo "$t: not installed"; done
    printf 'AI: engine %s | ncnn built %s | model %s\n' "$(ai_has_engine && echo yes || echo no)" "$([[ -s $d/work/inst/lib/libncnn.a ]] && echo yes || echo no)" "$AI_MODEL"
    echo; echo "=== recent warnings and errors ==="
    grep -E ' (ERR|WARN) ' "$JOURNAL" | tail -n 12 | cut -c1-200
    while IFS= read -r f; do
      [[ -n $f && $f != "$JOURNAL" ]] || continue
      echo; echo "=== ${f##*/} ($(date -r "$f" '+%F %H:%M')) - problem lines ==="
      tr '\r' '\n' < "$f" | grep -nE 'error:|Error:|ERROR|FAIL|failed|undefined|cannot|unable|Unable|fatal|denied|No space|Killed' | tail -n 10 | cut -c1-200
      echo "--- last lines ---"
      tr '\r' '\n' < "$f" | tail -n 20 | cut -c1-200
    done < <(log_files)
  } 2>/dev/null | { local line; while IFS= read -r line; do printf '%s\n' "${line//"$HOME"/$tl}"; done; } > "$REPORT_FILE"
}
ui_copy() {   # $1 file -> clipboard: Termux:API when it works, else the terminal's own clipboard code (OSC 52, about 5.6 KB)
  local z; z=$(fsize "$1")
  if command -v termux-clipboard-set >/dev/null 2>&1 && timeout 5 termux-clipboard-set < "$1" >/dev/null 2>&1; then ok "Copied: the whole report is in the clipboard."; return 0; fi
  [[ -t 1 ]] || { warn "No clipboard here. The report: $1"; return 1; }
  printf '\033]52;c;%s\a' "$(head -c 5600 -- "$1" | base64 | tr -d '\n')"
  ok "Copied$( (( z > 5600 )) && echo ' (first 5.6 KB: the newest errors)' ). Long-press in the chat and paste."
  info "  Nothing pasted? Use 'Save to Download' and attach the file."
}
report_save() {   # -> REPORT_SAVED in Download/vc-logs
  local dir=$HOME/storage/shared/Download/vc-logs
  [[ -d $HOME/storage/shared ]] || dir=$HOME/vc-logs
  mkdir -p "$dir" || { err "Cannot write to $(pretty "$dir")"; return 1; }
  printf -v REPORT_SAVED '%s/vc-report-%(%Y%m%d-%H%M%S)T.txt' "$dir" -1
  cp -f -- "$REPORT_FILE" "$REPORT_SAVED" || return 1
  ok "Saved: $(pretty "$REPORT_SAVED")"
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$REPORT_SAVED" >/dev/null 2>&1 & }
  return 0
}
log_menu() {
  local c i f
  local -a files=()
  while true; do
    clear_screen
    f=$(grep -c ' ERR ' "$JOURNAL" 2>/dev/null); ui_title "Logs & reports" "${f:-0} errors recorded"
    ui_items "1|Copy report" "2|Save file" "3|Share" "4|Show errors" "5|Open a log" "6|Clear logs" "b|Back"
    ui_read c || return
    case $c in
      1) vc_report; ui_copy "$REPORT_FILE"; pause;;
      2) vc_report; report_save; pause;;
      3) vc_report
         if report_save; then
           command -v termux-open >/dev/null 2>&1 && timeout 30 termux-open --send "$REPORT_SAVED" || warn "Sharing is not available: attach the file from Download/vc-logs."
         fi; pause;;
      4) vc_report; sed -n '/recent warnings/,$p' "$REPORT_FILE" | head -n 60; pause;;
      5) mapfile -t files < <(log_files)
         (( ${#files[@]} )) || { warn "No logs yet."; pause; continue; }
         for i in "${!files[@]}"; do printf ' %2d) %s  (%s)\n' $(( i + 1 )) "${files[i]##*/}" "$(human "$(fsize "${files[i]}")")"; done
         f=$(ask "Which one" "1")
         [[ $f =~ ^[0-9]+$ ]] && (( f >= 1 && f <= ${#files[@]} )) || continue
         f=${files[f-1]}
         if command -v less >/dev/null 2>&1; then less -R +G -- "$f"; else tail -n 80 -- "$f"; pause; fi;;
      6) if yesno "Delete all logs?" n; then
           while IFS= read -r f; do [[ -n $f ]] && rm -f -- "$f" "$f.old"; done < <(log_files)
           rm -f -- "$CONF_DIR/logs/report.txt"; ok "Logs deleted."; sleep 1
         fi;;
      b|B|"") return;;
      *) ui_bad "$c";;
    esac
  done
}

# ------------------------------------------------------------- main menu ----
print_plan() {
  local tot
  sum_sizes; tot=$SEL_BYTES
  printf '\n%s== Plan ==%s\n' "$C_B" "$C_0"
  printf '  Files      : %d (%s)\n' "${#SELECTED[@]}" "$(human "$tot")"
  printf '  Codec      : %s\n' "$(codec_label)"
  printf '  Quality    : %s\n' "$(mode_label)"
  printf '  Resolution : %s\n' "$(res_label)"
  printf '  Frame rate : %s\n' "$(fps_label)"
  printf '  Speed      : %s\n' "$SPEED"
  printf '  Audio      : %s\n' "$(audio_label)"
  printf '  Subtitles  : %s   (keep existing: %s)\n' "$(sub_mode_label)" "$(yn_label "$KEEP_SUBS")"
  printf '  Format     : %s   Parallel: %s job(s)\n' "$OUT_EXT" "$PARALLEL_JOBS"
  printf '  Output     : %s/%s%s.%s\n' "$(out_label)" "<name>" "$SUFFIX" "$OUT_EXT"
  (( DELETE_ORIG )) && printf '  %sOriginals will be deleted after success.%s\n' "$C_Y" "$C_0"
  echo
}
start_flow() {
  if (( ${#SELECTED[@]} == 0 )); then warn "Select at least one video first (option 1)."; pause; return; fi
  print_plan
  yesno "Start compression?" y || return
  run_batch
  pause
  finish_flow
}
main_menu() {
  local c n tot
  while true; do
    clear_screen
    n=${#SELECTED[@]}
    sum_sizes; tot=$SEL_BYTES
    ui_title "VidCompress $VERSION  ·  by $CREATOR" "${NCPU:-?} cores · ffmpeg ${FF_VER:-?}"
    printf '  %s%s%s\n' "$C_D" "$WEBSITE" "$C_0"
    (( PIN_N > 0 )) && printf '  %sCPU: %s%s\n' "$C_D" "$PIN_NOTE" "$C_0"
    if (( n == 0 )); then printf '  Files  : %snone yet - press 1%s\n' "$C_Y" "$C_0"
    else printf '  Files  : %s%d selected, %s%s\n' "$C_G" "$n" "$(human "$tot")" "$C_0"; fi
    printf '  Preset : %s\n' "$PRESET_NAME"
    printf '  Plan   : %s\n' "$(trunc "$(plan_line)")"
    ui_sec "COMPRESS"
    ui_items "1|Add videos" "2|Queue" "3|Preset" "4|Settings" "5|Profiles" "9|START"
    ui_sec "FIX & IMPROVE"
    ui_items "7|Repair" "e|Enhance" "a|AI center" "l|Remove logo" "k|Stabilize" "6|Subtitles"
    ui_sec "MORE"
    ui_items "f|Get frames" "8|Tools" "t|Speed lab" "w|W6W vault" "r|Results" "c|Clear files" "g|Logs" "0|Quit"
    ui_read c || exit 0
    case $c in
      1) choose_videos;;
      2) queue_menu;;
      3) preset_menu;;
      4) settings_menu;;
      5) profile_menu;;
      6) sub_studio;;
      7) repair_menu;;
      8) tools_menu;;
      9) start_flow;;
      f|F) frames_flow; pause;;
      l|L) tool_on_queue logo_tool_one "Remove logo"; pause;;
      k|K) tool_on_queue fs_tool_one "Frame stabilizer"; pause;;
      e|E) tool_on_queue enh_tool_one "Enhance"; pause;;
      t|T) race_menu;;
      w|W) w6w_menu;;
      r|R) results_menu;;
      c|C) SELECTED=();;
      a|A) ai_menu;;
      g|G) log_menu;;
      0|q|Q) exit 0;;
      *) ui_bad "$c";;
    esac
  done
}

# --------------------------------------------------------------------- CLI ---
usage() {
  cat <<EOF
VidCompress v$VERSION - ffmpeg video compression toolkit for Termux
Creator : $CREATOR
Website : $WEBSITE

Usage:
  vc                          interactive menu
  vc --sub                    subtitle studio (add / extract / remove SRT)
  vc [options] FILE|DIR ...   preload files/folders (menu opens unless -y)

Options:
  -p PRESET   balanced | quality | small | tiny | social | compat | fast | turbo | target | hardware | av1 | web
  -t MB       target size in MB (two-pass), e.g. -t 95
  -c CRF      constant quality (x265: 22-30, x264: 18-27, av1: 30-45; lower = better)
  -r PIXELS   max short side: 1080, 720, 480 ... (0 = keep original)
  -f FPS      max frame rate (0 = keep)
  -s SPEED    ultrafast ... medium ... veryslow
  -k CODEC    x265 | x264 | av1 | vp9 | hw265 | hw264
  -a AUDIO    copy | none | <kbps>   e.g. -a 64
  -S TIME     trim start (90, 1:30, 0:01:30)
  -E TIME     trim end
  -o DIR      output folder (default: next to the source)
  -j JOBS     parallel jobs, 1-8 (default 1; try 2-3 for hw encoders)
  -d          delete originals after verified success
  -y          start immediately, no menu
  -h          this help

Subtitle options:
  --srt FILE       embed FILE as a soft (selectable) subtitle track
  --srt-burn FILE  burn FILE permanently into the video picture
  --nosrt          no subtitle handling at all
  --keepsubs       keep the video's existing subtitle tracks (default)
  --nosubs         drop existing subtitle tracks
  --mkv            output as .mkv instead of .mp4
  (FILE='auto' finds a .srt with the same name next to the video)

Frame extractor (every frame between two times -> a NEW folder):
  --frames FILE          with -S START -E END (end: 1:40 | 100 | +10 = 10 s after start)
                         range = [start, end): start frame in, end frame out
  --frame-format FMT     jpg (default) | png | bmp | webp
  --frame-quality N      jpg/webp quality 1-31 (1 = best, default 2)
  --frame-step N|key     every Nth frame, or "key" = keyframes only (very fast)
  --frame-height PX      scale pictures to at most PX high (default: original)
  -o DIR                 create the frames folder inside DIR (default: next to video)
  (no -S/-E in a terminal: an interactive question-and-answer flow starts)

Speed tools:
  --race FILE            encode a sample with every preset: real speed, size, time, quality
  --race-cores FILE      same encode on all cores / fewer threads / big cores only
  --stamina FILE         heat test: repeat an encode, watch speed + temperature + clock
  --race-all FILE        all three (a few minutes); --no-quality skips the SSIM scoring
  --cpu                  show CPU layout (big/little), pinning and readable sensors
  --tune [FILE]          AUTO-TUNE: test this phone, pick + save the best preset and CPU setup
  --repair-lab FILE      test EVERY repair method on a video (time, size, plays-to-the-end,
                         problems left) and keep the best:  [--ref HEALTHY.mp4] [--sample]
  --w6w CMD ...          .w6w vault (encrypted container for video, pictures, audio, text, scripts):
                           pack OUT.w6w FILE|FOLDER ...  [--squeeze] [--password] [--comment TEXT]
                           info F.w6w | verify F.w6w | play F.w6w [N] | key show|export|import HEX|new
                           extract F.w6w [-o DIR] [N ...] | convert F.w6w [--to FMT] [-o DIR] [N ...]
  --goal G               for --tune: speed | balanced (default) | size | quality
  --cores all|auto|LIST  all cores (default), the fast cores only (auto), or e.g. 4-7
  --threads N            fixed encoder thread budget (0 = auto)
  --resume               skip files whose finished output already exists
  --lanczos              sharper downscaling (files ~5% bigger); --bicubic = default
  --format FMT           output container: mp4 (default) | mkv | webm | mov | avi | ts
  --no-deint             do not deinterlace DVD / TV sources;  --autocrop = remove black bars

Repair & sync options:
  --repair FILE...       fix A/V drift and make the file play on any TV/USB
                         player. Smart tiers: remux-only / audio-only /
                         video-only / full rebuild - the fastest path that
                         really fixes it (turbo x264 by default). Add -j N
                         to repair several files in parallel.
  --diagnose FILE        report sync / TV-compatibility problems (no changes)
  --quickfix FILE        remux only, no re-encode: faststart + clean timestamps
  --sync-shift MS FILE   shift the audio: +250 = delay 250 ms, -250 = advance
  --fps RATE             force the output frame rate for --repair (e.g. 25)
  --repair-crf N         repair re-encode quality (default 16 = turbo: same
                         quality as 18 @ medium, about 2x faster)
  --repair-preset NAME   repair encoder speed (default veryfast)
  --oldtv                ultra compatibility: Main profile, no B-frames, <=30 fps
  --stereo               downmix surround audio to stereo

Logo remover (finds fixed logos / watermarks by itself and paints them out):
  --delogo FILE|DIR ...  detect + remove. Keeps the quality: x264 CRF 17, audio copied, same size
                         and container (any normal option such as -p / -c / -r overrides that)
  --logo-detect FILE     only show WHERE the logos are (+ a preview picture), encode nothing
  --logo-box X:Y:W:H     give the logo's place yourself (pixels, repeat for several logos;
                         add @5-12,30-41 to remove it only in those seconds)
  --logo-sens S          low | normal (default) | high  - how easily faint logos are accepted
  --logo-mode T          fixed (default) | moving  - moving = hops between places / comes and goes
                         (scans overlapping windows from the very first frame, finds each place and WHEN it is there; slower)
  --logo-window S        moving: length of one scanning window in seconds (default 3, try 2 for very fast hops)
  --logo-windows N       moving: at most N windows over the video (default 90; more = finer timeline, slower)
  --logo-overlap P       moving: how much neighbouring windows overlap, percent (default 50; 0 = side by side)
  --logo-no-refine       keep the first (coarser) box instead of re-checking every logo at full resolution
  --logo-fast-seek       sample frames by the nearest keyframe (faster on long-GOP video, a little less exact)
  --logo-no-open         do not open the preview picture automatically
  --logo-fill M          smart (default: outline-following fill + grain/texture) | simple | box
  --logo-preview         save a before/after picture next to the video (every logo is boxed in red and
                         NUMBERED; in the question step type a number to resize / move / re-check it)
  -y with --delogo       no questions: whatever is found is removed. Without -y vc shows the
                         places it found and asks first.

Enhancer (pictures and videos: it LOOKS at the material first and fixes only what it needs):
  --enhance FILE ...     measures noise, block artefacts, softness, brightness and colour, then builds:
                         deblock -> denoise -> deband -> enlarge (lanczos) -> detail (CAS + clarity) -> tone/colour -> grain.
                         Clean material is left alone. Small material (video up to 540p, pictures under ~1 MP) is enlarged 2x.
  --enhance-preset P     auto (default) | restore (old / compressed: stronger) | upscale (2x + sharp) | crisp | clean (only noise + blocks)
  --enhance-level N      1 gentle | 2 normal (default) | 3 strong
  --enhance-scale S      auto | none | 2x | 3x | 4x | 1080p | 2160p | 1920x1080
  --enhance-denoise D / --enhance-deblock D    auto | off | 1 | 2 | 3
  --enhance-sharpen X    auto | off | 0.1 - 0.85          --enhance-color auto|on|off    --enhance-grain auto|on|off
  --enhance-fps N        frame-rate interpolation to N fps (slow)       --enhance-format same|png|jpg|webp   (pictures)
  --enhance-analyze      only show what was measured and what would be done
  --enhance-engine E     auto | classic | ai   -  an AI upscaler is used when installed (realesrgan-ncnn-vulkan, realsr-ncnn-vulkan,
                         waifu2x-ncnn-vulkan) or given with  --enhance-ai-cmd "mytool -i {indir} -o {outdir} -s {scale}"
  The result keeps the quality: x264 CRF 15 (videos), JPEG quality 1 / PNG (pictures), audio copied.

AI mode (Real-ESRGAN, open source; downloads and builds itself the first time, runs on the phone's CPU):
  --enhance-preset ai    enlarge with AI (2x by default; --enhance-scale 4x for more). Pictures up to ~2.5 MP; videos are done picture by picture
                         (vc measures one picture first and tells you how long it will take)
  --ai-model M           lite (default: 2.4 MB, fast)  |  standard (33 MB, best quality, ~15x slower)  |  art (9 MB, drawings / anime)
  --ai-install           download + build the engine and the model now      --ai-status   what is installed
  --ai-tile N            tile size (default 128; lower it when memory is short)     --ai-threads N     (default: the fast cores)
  --enhance-ai-limit MIN refuse AI jobs that would take longer than MIN minutes (default 180)

Frame stabilizer (finds a screen / phone / sheet of paper / picture frame in the picture, follows it in EVERY
picture with sub-pixel edge tracking, and steadies it):
  --frame-stab MODE FILE ...   MODE =
        lock      the frame stays in ONE place, the scene moves around it (uncovered parts: black or transparent)
        isolate   like lock, but only the frame's content is kept, the rest is black or transparent
        crop      a new picture that is only the frame's content: straightened (no perspective) and perfectly still
        inplace   the frame is steadied (it keeps only its own slow path), the rest of the picture stays as it is
        global    no frame: the whole picture is steadied (vidstab; deshake if this ffmpeg has no vidstab)
  --frame-bg B           lock / isolate: black (default) | alpha  (transparent = WebM VP9 with alpha channel)
  --frame-detect         only show what the frame finder sees (+ a preview picture), encode nothing
  --frame-corners "P P P P"  give the frame yourself: 4 points x,y in pixels or % (any order), e.g. "20%,15% 80%,15% 80%,85% 20%,85%"
  --frame-pick N         use candidate N when the finder shows several (the preview numbers them)
  --frame-smooth S       seconds the frame may drift (inplace default 0.8; others 0 = hold completely still)
  --frame-inset P        leave P percent of the frame's edge out (to cut a bezel away)
  --frame-aspect W:H     crop: force the shape of the result (default: measured from the perspective)
  --frame-margin P       inplace: how far around the frame the steadied picture reaches (default: automatic)
  --frame-detail D       low | normal (default) | high - the size of the pictures the tracker works on
  --frame-preview        save the preview picture (numbered outlines) next to the video
  The result keeps the quality: x264 CRF 16, audio copied. Mode "lock/isolate" with --frame-bg alpha writes a .webm.

Other commands:
  vc --setup [GROUP]  install everything the features need (ffmpeg, openssl, xz, tar, gpac ...);
                      GROUP = all (default) | core | w6w | perf | repair | extras | ai
  vc --logs       log center (copy / save / share a report)
  vc --report     make the report now, save it to Download and copy it
  vc --doctor     show which tools are installed (and offer to install the missing ones)
  vc --selftest [full|ai]   automatic self-test on this phone: compress, containers, frames, repair, .w6w ...
  vc --install    install this script as the 'vc' command
  vc --version

Examples:
  vc -y -p target -t 95 movie.mp4             # under 100 MB, 720p
  vc -y -p av1 movie.mp4                      # next-gen AV1, smallest files
  vc -y -j 3 -p turbo ~/storage/movies       # 3 files at once
  vc -y --srt auto -p balanced movie.mp4      # compress + embed movie.srt
  vc -y --srt-burn auto -p social movie.mp4   # compress + burn subtitles
  vc -y -p small --mkv movie.mp4              # mkv output (native srt subs)
  vc --diagnose movie.mkv                     # what is wrong with this file?
  vc --repair movie.mkv                       # fix drift, TV-ready output
  vc --repair --oldtv movie.mkv               # ancient TV / USB stick mode
  vc --repair -j 4 *.mp4                      # repair 4 files at once
  vc --sync-shift -250 movie.mp4              # audio was 250 ms late
  vc --frames movie.mp4 -S 1:30 -E 1:40       # all frames 1:30 -> 1:40, new folder
  vc --frames movie.mp4 -S 90 -E +5 --frame-format png
  vc --frames movie.mp4 -S 0 -E 60 --frame-step key --frame-height 480
  vc --race movie.mp4                         # which preset suits this phone?
  vc movie.mp4 -p turbo -y                    # options may follow the file
  vc movie.mkv -p web -y                      # VP9 + Opus in WebM (websites)
  vc --delogo movie.mp4                       # finds the logo, shows it, asks, removes it
  vc --delogo -y --logo-sens high clip.mp4    # no questions, also catches faint logos
  vc --delogo --logo-box 1500:40:360:120 -y clip.mp4   # logo at x=1500 y=40, 360x120 px
  vc --delogo --logo-mode moving clip.mp4     # a watermark that hops between corners
  vc --frame-stab crop tv_clip.mp4            # only the TV screen, straightened and still
  vc --enhance old_clip.mp4                   # look, then clean / enlarge / sharpen as needed
  vc --enhance --enhance-preset restore --enhance-scale 2x photo.jpg
  vc --enhance --enhance-preset ai photo.jpg            # Real-ESRGAN (installs itself the first time)
  vc --frame-stab lock --frame-bg alpha phone.mp4   # phone screen locked, transparent around it (WebM)
  vc --frame-stab isolate --frame-corners "20%,15% 80%,15% 80%,85% 20%,85%" clip.mp4
  vc --w6w pack trip.w6w movie.mp4 movie.srt cover.jpg notes.txt   # one encrypted file
  vc --w6w info trip.w6w ;  vc --w6w convert trip.w6w --to mp4
  vc old_dvd.vob --format mp4 --autocrop -y   # DVD rip: deinterlaced, bars removed
EOF
}

cleanup() {
  if [[ -n $BATCH_TMP && -d $BATCH_TMP ]]; then
    local m
    for m in "$BATCH_TMP"/part_*; do
      [[ -f $m ]] || continue
      rm -f -- "$(cat -- "$m" 2>/dev/null)" 2>/dev/null
      rm -f -- "$m"
    done
    rm -rf -- "$BATCH_TMP"
  fi
  [[ -n $TMPD ]] && rm -rf -- "$TMPD"
  [[ -n $UI_TASK_PID ]] && kill -TERM -- "-$UI_TASK_PID" 2>/dev/null
  [[ -n $SPIN_PID ]] && kill "$SPIN_PID" 2>/dev/null
  [[ -n $SPIN_FILE && $SPIN_FILE != /dev/null ]] && rm -f -- "$SPIN_FILE"
  local d
  for d in "$ENH_D" "$LGD" "$FSD"; do [[ -n $d && -d $d ]] && rm -rf -- "$d"; done
  [[ -n $FREQ_PID ]] && kill "$FREQ_PID" 2>/dev/null
  [[ -n $FREQ_FILE ]] && rm -f -- "$FREQ_FILE"
  # remove the local build area with anything left in it (crashed jobs etc.)
  [[ -n $STAGE_ROOT && -d $STAGE_ROOT ]] && rm -rf -- "$STAGE_ROOT"
  wake_unlock
}
on_int() {
  [[ -n $UI_TASK_PID ]] && kill -TERM -- "-$UI_TASK_PID" 2>/dev/null
  [[ -n $SPIN_PID ]] && kill "$SPIN_PID" 2>/dev/null
  printf '\n'; warn "Interrupted - cleaning up."
  [[ -n $CUR_TMP ]] && rm -f -- "$CUR_TMP"
  if [[ -n $CUR_CLAIM && -f $CUR_CLAIM && ! -s $CUR_CLAIM ]]; then rm -f -- "$CUR_CLAIM" "$CUR_CLAIM.vcmove"; fi
  [[ -n $CUR_TMPDIR && -d $CUR_TMPDIR ]] && rm -rf -- "$CUR_TMPDIR"
  [[ -n $FREQ_PID ]] && kill "$FREQ_PID" 2>/dev/null
  exit 130
}

# ======================================================================= .W6W VAULT
W6W_REQUIRED=(w6w_pbkdf2 w6w_has_saltlen w6w_hex_rand w6w_hex2bin w6w_field w6w_enc w6w_dec w6w_is w6w_fp w6w_device_key w6w_read_secret
  w6w_secret_for w6w_derive w6w_unlock w6w_stream w6w_detect w6w_pack w6w_load w6w_take w6w_restore
  w6w_extract w6w_convert w6w_play w6w_verify_pack)
# A .w6w file is ONE encrypted container that can hold anything: videos, pictures, audio,
# text, scripts (.sh .py ...), subtitles, documents, other files. vc looks at every item
# when it is packed, remembers what it is (kind, codecs, size, linked subtitle) and can
# later list, play/view, extract and convert it. Only vc + the right key can open it.
#
#   file layout (v1)          bytes
#     "W6W1"                  0-3    magic
#     mode  'D' | 'P'         4      D = this phone's device key, P = password
#     flags + reserved        5-7    byte 5: 2 = 16-byte salt, 200000 rounds ; 3 = 16-byte salt, 600000 rounds (password)
#                                            0 / 1 = old files (before 3.8.1): 8-byte salt, 200000 / 600000 rounds
#     salt                    8-23   16 random bytes (PBKDF2)        (old files: 8-15)
#     iv                      24-39  16 random bytes (AES-CBC)       (old files: 16-31)
#     ciphertext              40-... AES-256-CBC( tar( W6W.MANIFEST, e001, e002 ... ) )   (old files: from 32)
#     HMAC-SHA256             last 32 bytes, over everything before it (encrypt-then-MAC)
#   keys: PBKDF2-HMAC-SHA256 (600000 rounds in password mode, 200000 for older files); separate keys for encryption and MAC.
W6W_ITER=200000; W6W_OFF=40
W6W_SQUEEZE=0; W6W_PWMODE=0; W6W_TO=""; W6W_COMMENT=""; W6W_SECRET=""; W6W_MAC_SECRET=""
W6W_KEY=""; W6W_IV=""; W6W_MK=""; W6W_DEVKEY=""; W6W_PASSWORD=${W6W_PASSWORD:-}; LAST_OUT=""
W_CREATED=""; W_COMMENT_TXT=""; W_N=0; WD_KIND=""; WD_EXT=""; WD_DETAIL=""; WD_DUR=""
declare -a W_KIND=() W_EXT=() W_STORED=() W_SIZE=() W_DUR=() W_FOR=() W_MT=() W_DETAIL=() W_NAME=()

w6w_have_tools() {
  local f
  for f in "${W6W_REQUIRED[@]}"; do
    declare -F "$f" >/dev/null || { err "Internal error: this vc.sh is incomplete (function '$f' is missing). Get a fresh copy, then run:  vc --selftest"; return 1; }
  done
  ensure_tool openssl openssl-tool ".w6w encryption" || return 1
  ensure_tool tar tar "the .w6w container" || return 1
  ensure_tool xz xz-utils ".w6w text compression" || return 1
  tool_have od || { err "'od' (coreutils) is missing: pkg install coreutils"; return 1; }
  return 0
}
w6w_hex_rand() { head -c "$1" /dev/urandom | od -An -v -tx1 | tr -d ' \n'; }
w6w_hex2bin()  { local esc; esc=$(sed 's/../\\x&/g' <<<"$1"); printf '%b' "$esc"; }
w6w_field()    { od -An -v -tx1 -j "$2" -N "$3" -- "$1" | tr -d ' \n'; }          # file offset length -> hex
w6w_enc()      { printf '%s' "$1" | od -An -v -tx1 | tr -d ' \n' | sed 's/../%&/g'; }   # every byte as %HH
w6w_dec()      { local s=${1//%/\\x}; printf '%b' "$s"; }
w6w_is()       { [[ $(head -c 4 -- "$1" 2>/dev/null) == W6W1 ]]; }
w6w_fp()       { printf '%s' "$1" | sha256sum | cut -c1-12; }

w6w_device_key() {   # W6W_DEVKEY = this install's random 256-bit key (created once, mode 600)
  local kf="$CONF_DIR/w6w.key"
  if [[ ! -s $kf ]]; then
    mkdir -p "$CONF_DIR"
    ( umask 077; w6w_hex_rand 32 > "$kf" )
    W6W_DEVKEY=$(<"$kf")
    warn "A new device key was created [$(w6w_fp "$W6W_DEVKEY")]. Back it up now: vc --w6w key export  (after a reinstall or data wipe, device-mode .w6w files cannot be opened without it)."
  fi
  W6W_DEVKEY=$(<"$kf")
}

w6w_read_secret() {   # $1 prompt -> REPLY_SECRET (every typed character shows as *, backspace works)
  local prompt=$1 ch pw="" junk
  printf '%s' "$prompt" >&2
  while IFS= read -r -s -n1 ch; do
    case $ch in
      ""|$'\r') break;;                                             # Enter
      $'\177'|$'\b') if [[ -n $pw ]]; then pw=${pw%?}; printf '\b \b' >&2; fi;;
      $'\e') read -r -s -n2 -t 0.05 junk;;                          # arrow keys etc.: ignore
      *) pw+=$ch; printf '*' >&2;;
    esac
  done
  printf '\n' >&2
  REPLY_SECRET=$pw
}
w6w_secret_for() {   # $1 mode D|P  $2 "confirm" (ask twice when creating) -> W6W_SECRET
  local a b
  case $1 in
    D) w6w_device_key; W6W_SECRET=$W6W_DEVKEY;;
    P) if [[ -n $W6W_PASSWORD ]]; then W6W_SECRET=$W6W_PASSWORD
       else
         [[ -t 0 ]] || { err "Password needed: set W6W_PASSWORD or run in a terminal."; return 1; }
         info "Type the password - each letter shows as *   (⌫ deletes, Enter finishes)"
         w6w_read_secret "Password: "; a=$REPLY_SECRET
         if [[ ${2:-} == confirm ]]; then
           w6w_read_secret "Repeat password: "; b=$REPLY_SECRET
           [[ $a == "$b" ]] || { err "The two passwords differ."; return 1; }
         fi
         [[ -n $a ]] || { err "Empty password."; return 1; }
         W6W_SECRET=$a; W6W_PASSWORD=$a          # remembered for this run only
       fi;;
    *) err "Unknown W6W mode '$1'."; return 1;;
  esac
}
w6w_has_saltlen() {   # 0 = "openssl enc -saltlen" (3.2+) exists AND gives the right key (known-answer test)
  local k
  k=$(W6W_KAT=vc-kat openssl enc -aes-256-cbc -pbkdf2 -saltlen 16 -iter 1000 -md sha256 -S 000102030405060708090a0b0c0d0e0f -pass env:W6W_KAT -P 2>/dev/null | sed -n 's/^key=//p')
  [[ ${k,,} == 2a980acda75738891f509c1644d383d2f6fef4d771829099cf0019dffdab8800 ]]
}
w6w_pbkdf2() {   # $1 NAME of the variable that holds the secret  $2 salt (16 or 32 hex digits)  $3 rounds -> 64 hex digits
  local k hp
  if (( ${#2} == 16 )); then       # old files
    k=$(openssl enc -aes-256-cbc -pbkdf2 -iter "$3" -md sha256 -S "$2" -pass "env:$1" -P 2>/dev/null | sed -n 's/^key=//p')
  elif w6w_has_saltlen; then
    k=$(openssl enc -aes-256-cbc -pbkdf2 -saltlen 16 -iter "$3" -md sha256 -S "$2" -pass "env:$1" -P 2>/dev/null | sed -n 's/^key=//p')
  else                             # openssl 3.0 / 3.1: the same PBKDF2 through "openssl kdf" (the secret is on its command line for that moment)
    hp=$(printf '%s' "${!1}" | od -An -v -tx1 | tr -d ' \n')
    k=$(openssl kdf -keylen 32 -kdfopt digest:SHA2-256 -kdfopt "hexpass:$hp" -kdfopt "hexsalt:$2" -kdfopt "iter:$3" PBKDF2 2>/dev/null | tr -d ': \r\n')
  fi
  [[ ${#k} -eq 64 ]] && printf '%s' "$k"
}
w6w_derive() {   # $1 salt-hex  [$2 PBKDF2 rounds] -> W6W_KEY (encryption) and W6W_MK (MAC), both hex
  local it=${2:-$W6W_ITER} rc=0
  export W6W_SECRET W6W_MAC_SECRET="mac:$W6W_SECRET"
  W6W_KEY=$(w6w_pbkdf2 W6W_SECRET "$1" "$it") || rc=1
  W6W_MK=$(w6w_pbkdf2 W6W_MAC_SECRET "$1" "$it") || rc=1
  export -n W6W_SECRET W6W_MAC_SECRET      # do not hand the secret to later programs
  return $rc
}
w6w_unlock() {   # $1 file -> W6W_KEY W6W_IV W6W_MK W6W_OFF ; ALWAYS verifies the MAC (wrong key / damaged or changed file)
  local f=$1 mode sz mac want salt fl it sl
  w6w_have_tools || return 1
  w6w_is "$f" || { err "Not a .w6w file: $f"; return 1; }
  mode=$(head -c 5 -- "$f" | tail -c 1)
  fl=$(w6w_field "$f" 5 1)
  case $fl in
    00) it=200000; sl=8;;  01) it=600000; sl=8;;
    02) it=200000; sl=16;; 03) it=600000; sl=16;;
    *) err "This .w6w was made by a newer vc (format flag $fl) - update vc."; return 1;;
  esac
  w6w_secret_for "$mode" || return 1
  W6W_OFF=$(( 24 + sl ))
  salt=$(w6w_field "$f" 8 "$sl"); W6W_IV=$(w6w_field "$f" $(( 8 + sl )) 16)
  [[ ${#salt} -eq $(( sl * 2 )) && ${#W6W_IV} -eq 32 ]] || { err "The .w6w header is damaged."; return 1; }
  sz=$(stat -c %s -- "$f"); (( sz >= W6W_OFF + 48 )) || { err "File is too short / damaged."; return 1; }
  w6w_derive "$salt" "$it" || { err "Key derivation failed (is openssl working?)."; return 1; }
  mac=$(head -c -32 -- "$f" | openssl dgst -sha256 -mac HMAC -macopt "hexkey:$W6W_MK" -binary | od -An -v -tx1 | tr -d ' \n')
  want=$(w6w_field "$f" $(( sz - 32 )) 32)
  if [[ $mac != "$want" ]]; then
    err "Cannot open: wrong key/password, or the file was changed or damaged."
    [[ $mode == P ]] && W6W_PASSWORD=""
    return 1
  fi
  return 0
}
w6w_stream() { tail -c +$(( W6W_OFF + 1 )) -- "$1" | head -c -32 | openssl enc -d -aes-256-cbc -K "$W6W_KEY" -iv "$W6W_IV"; }

# ---------------------------------------------------------------- what is this file?
w6w_detect() {   # $1 file -> WD_KIND WD_EXT WD_DETAIL WD_DUR
  local f=$1 ext n line k v ctype codec w h br dur vc="" ac="" vw="" vh="" ab="" nf="" isvid=0 isaud=0 fmtn=
  local -a P
  n=${f##*/}; ext=""; [[ $n == *.* ]] && ext=${n##*.}; ext=${ext,,}
  WD_KIND=other; WD_EXT=$ext; WD_DETAIL=""; WD_DUR=""
  case $ext in
    srt|ass|ssa|vtt|sub|sbv|ttml|smi|lrc) WD_KIND=subtitle; WD_DETAIL=$ext; return 0;;
    sh|bash|zsh|ksh|fish|py|pl|rb|php|lua|js|mjs|ps1|bat|cmd|awk|sed|jl|rs|go|c|cpp|h|java|kt|swift)
      WD_KIND=script; WD_DETAIL="$ext source"; return 0;;
    txt|md|log|csv|tsv|json|xml|yaml|yml|ini|conf|cfg|toml|html|htm|css|rst|tex|svg|rtf|srt)
      WD_KIND=text; WD_DETAIL="$ext text"; [[ $ext == svg ]] && WD_KIND=image; return 0;;
    pdf|doc|docx|xls|xlsx|ppt|pptx|odt|ods|odp|epub|mobi) WD_KIND=document; WD_DETAIL=$ext; return 0;;
    zip|rar|7z|tar|gz|tgz|xz|bz2|zst|apk|iso) WD_KIND=archive; WD_DETAIL=$ext; return 0;;
    bin|dat|dll|exe|so|db|sqlite|dex|odex|img|elf|o|a|class|pyc|wasm) WD_KIND=other; WD_DETAIL="binary ($ext)"; return 0;;
  esac
  # look inside with ffprobe (pictures, audio and video of any format ffmpeg knows)
  while IFS= read -r line; do
    ctype=""; codec=""; w=""; h=""; br=""; dur=""; fnm=""
    IFS='|' read -ra P <<<"$line"
    for k in "${P[@]:1}"; do
      v=${k#*=}; k=${k%%=*}
      case $k in format_name) fnm=$v;; codec_type) ctype=$v;; codec_name) codec=$v;; width) w=$v;; height) h=$v;; bit_rate) br=$v;; duration) dur=$v;; nb_frames) nf=$v;; esac
    done
    case ${P[0]} in
      format) [[ $dur =~ ^[0-9]+(\.[0-9]+)?$ ]] && WD_DUR=$dur; fmtn=$fnm;;
      stream)
        case $ctype in
          video) if (( ! isvid )); then isvid=1; vc=$codec; vw=$w; vh=$h; fi;;
          audio) if (( ! isaud )); then isaud=1; ac=$codec; [[ $br =~ ^[0-9]+$ ]] && ab=$(( br / 1000 )); fi;;
        esac;;
    esac
  done < <(ffprobe -v error -show_entries 'format=duration,format_name:stream=codec_type,codec_name,width,height,bit_rate,nb_frames' -of compact -- "$f" 2>/dev/null)
  # ffprobe "recognises" random binary or plain text as ANSI-art / teletext: not real media
  case $fmtn in tty|bin|xbin|ansi|idf|adf|artworx|tmv|image_*pipe*|"") [[ $fmtn == image_* ]] || { isvid=0; isaud=0; };; esac
  case $vc in bintext|xbin|idf|ansi|ascii|tty) isvid=0;; esac
  if (( isvid )); then
    case $ext in
      jpg|jpeg|jfif|png|webp|bmp|tif|tiff|gif|heic|heif|avif|ico|apng) WD_KIND=image;;
      *) case $vc in
           mjpeg|png|bmp|tiff|webp|jpegls|jpeg2000|apng|gif)
             if [[ $nf =~ ^[0-9]+$ ]] && (( nf <= 1 )); then WD_KIND=image; else WD_KIND=video; fi;;
           *) WD_KIND=video;;
         esac;;
    esac
    if [[ $WD_KIND == image ]]; then WD_DETAIL="$vc ${vw}x${vh}"; WD_DUR=""
    else WD_DETAIL="$vc${ac:++$ac} ${vw}x${vh}"; fi
    return 0
  fi
  if (( isaud )); then WD_KIND=audio; WD_DETAIL="$ac${ab:+ ${ab}k}"; return 0; fi
  # not media: text, script or something else
  if [[ -s $f ]] && LC_ALL=C grep -Iq . -- "$f" 2>/dev/null; then
    if [[ $(head -c 2 -- "$f") == '#!' ]]; then WD_KIND=script; WD_DETAIL="script ($(head -n1 -- "$f" | cut -c1-30))"
    else WD_KIND=text; WD_DETAIL="text"; fi
    return 0
  fi
  WD_KIND=other; WD_DETAIL="binary"
  return 0
}
w6w_label() {   # kind -> short upper-case label
  case $1 in video) echo VIDEO;; image) echo IMAGE;; audio) echo AUDIO;; subtitle) echo SUBTITLE;; text) echo TEXT;; script) echo SCRIPT;; document) echo DOCUMENT;; archive) echo ARCHIVE;; *) echo FILE;; esac
}

# ---------------------------------------------------------------- squeeze (smaller before packing)
w6w_squeeze() {   # $1 file $2 kind $3 workdir -> W_SQ = path to use (the original when nothing smaller was made)
  local f=$1 kind=$2 wd=$3 out snap="" insz osz
  W_SQ=$f
  insz=$(fsize "$f")
  case $kind in
    video)
      snap=$(mktemp) || return 0
      write_settings "$snap"
      OUTDIR=$wd; SUFFIX="_w6w"; SUB_MODE=off; DELETE_ORIG=0; TRIM_START=""; TRIM_END=""; SKIP_DONE=0
      LAST_OUT=""
      compress_file "$f" 0 0 >&2 || true
      load_conf "$snap"; rm -f -- "$snap"
      if [[ -n $LAST_OUT && -s $LAST_OUT ]]; then
        osz=$(fsize "$LAST_OUT")
        if (( osz < insz )); then W_SQ=$LAST_OUT; else rm -f -- "$LAST_OUT"; fi
      fi;;
    image)
      [[ $WD_EXT == gif || $WD_EXT == svg ]] && return 0
      have_enc libwebp || return 0
      out="$wd/sq_$$_${RANDOM}.webp"
      if ffmpeg -nostdin -v error -y -i "$f" -frames:v 1 -c:v libwebp -quality 82 "$out" 2>>"$LOG" && [[ -s $out ]] && (( $(fsize "$out") < insz )); then W_SQ=$out; else rm -f -- "$out"; fi;;
    audio)
      if have_enc libopus; then out="$wd/sq_$$_${RANDOM}.opus"; ffmpeg -nostdin -v error -y -i "$f" -vn -c:a libopus -b:a 64k "$out" 2>>"$LOG"
      else out="$wd/sq_$$_${RANDOM}.m4a"; ffmpeg -nostdin -v error -y -i "$f" -vn -c:a aac -b:a 96k "$out" 2>>"$LOG"; fi
      if [[ -s $out ]] && (( $(fsize "$out") < insz )); then W_SQ=$out; else rm -f -- "$out"; fi;;
  esac
  return 0
}

# ---------------------------------------------------------------- pack
w6w_collect() {   # args: files and folders -> W_LIST (every regular file, folders walked, any type)
  local a f
  W_LIST=()
  for a in "$@"; do
    a=${a#[\'\"]}; a=${a%[\'\"]}; a=${a/#\~/$HOME}
    if [[ -d $a ]]; then
      while IFS= read -r f; do [[ -n $f ]] && W_LIST+=("$f"); done < <(find -H "$a" -type f ! -name '.*' 2>/dev/null | LC_ALL=C sort)
    elif [[ -f $a ]]; then W_LIST+=("$(readlink -f -- "$a")")
    else warn "Not found: $a"; fi
  done
  (( ${#W_LIST[@]} ))
}
w6w_verify_pack() { spin_start "verifying the vault"; w6w_verify_pack_run "$@"; local rc=$?; spin_stop; return $rc; }
w6w_verify_pack_run() {   # $1 file $2 expected item count: the container must open, list every item and decrypt completely
  local f=$1 want=$2 cnt
  w6w_unlock "$f" || return 1
  w6w_load "$f" || return 1
  (( W_N == want )) || { err "Manifest lists $W_N item(s), expected $want."; return 1; }
  cnt=$(w6w_stream "$f" 2>/dev/null | tar -tf - 2>/dev/null | wc -l)
  (( cnt == want + 1 )) || { err "The archive holds $cnt entries, expected $(( want + 1 ))."; return 1; }
  return 0
}
w6w_pack() {   # $1 output .w6w  then files/folders   (uses W6W_PWMODE, W6W_SQUEEZE, W6W_COMMENT)
  local out=$1 f i n=0 mode=D kind wd man name ext stored src size dur forid mt base b2 j k smp smb xzl
  local -a pf=() ek=() ee=() es=() ez=() ed=() eg=() en=() et=() ef=() ep=() fl=()
  shift
  w6w_have_tools || return 1
  w6w_collect "$@" || { err "Nothing to pack."; return 1; }
  (( W6W_PWMODE )) && mode=P
  w6w_secret_for "$mode" confirm || return 1
  [[ $out == *.w6w ]] || out="$out.w6w"
  wd=$(mktemp -d) || return 1
  # 1) look at every file, 2) optionally squeeze it, 3) store it (text-like files are xz-compressed)
  for f in "${W_LIST[@]}"; do
    n=$(( n + 1 ))
    w6w_detect "$f"; kind=$WD_KIND; ext=$WD_EXT; name=${f##*/}
    src=$f
    if (( W6W_SQUEEZE )) && [[ $kind == video || $kind == image || $kind == audio ]]; then
      info "[$n/${#W_LIST[@]}] squeezing $kind: $(trunc "$name")"
      w6w_squeeze "$f" "$kind" "$wd"; src=$W_SQ
    fi
    size=$(fsize "$src"); dur=${WD_DUR:-0}; mt=$(stat -c %Y -- "$f" 2>/dev/null || echo 0)
    stored=raw
    case $kind in
      text|script|subtitle|document)
        xzl=-9e; (( size > 52428800 )) && xzl=-6        # huge text: a faster level
        if xz $xzl -T0 -c -- "$src" > "$wd/e$(printf '%03d' $n)" 2>/dev/null && [[ -s $wd/e$(printf '%03d' $n) ]]; then stored=xz
        else rm -f -- "$wd/e$(printf '%03d' $n)"; ln -s -- "$src" "$wd/e$(printf '%03d' $n)"; fi;;
      other)
        # compress only if a quick 1 MB sample shows it is worth it (random/encrypted data is not)
        smp=$(head -c 1048576 -- "$src" | xz -1 -c 2>/dev/null | wc -c); smb=$(( size < 1048576 ? size : 1048576 ))
        if (( smb > 0 && smp * 100 < smb * 85 )) && xz -6 -T0 -c -- "$src" > "$wd/e$(printf '%03d' $n).try" 2>/dev/null \
             && (( $(fsize "$wd/e$(printf '%03d' $n).try") * 100 < size * 95 )); then
          mv -f -- "$wd/e$(printf '%03d' $n).try" "$wd/e$(printf '%03d' $n)"; stored=xz
        else rm -f -- "$wd/e$(printf '%03d' $n).try"; ln -s -- "$src" "$wd/e$(printf '%03d' $n)"; fi;;
      *) ln -s -- "$src" "$wd/e$(printf '%03d' $n)";;
    esac
    if [[ $src != "$f" ]]; then   # squeezed: the stored name/extension follows the new file
      name="${name%.*}.${src##*.}"; ext=${src##*.}
    fi
    ext=${ext//[^A-Za-z0-9_+-]/}; ext=${ext:0:16}
    ek[n]=$kind; ee[n]=${ext:-none}; es[n]=$stored; ez[n]=$size; ed[n]=$dur; et[n]=$mt; ep[n]=$(w6w_enc "$WD_DETAIL"); en[n]=$(w6w_enc "$name"); eg[n]=${name%.*}
    ef[n]=0
  done
  # link each subtitle to the video with the same base name
  for (( i = 1; i <= n; i++ )); do
    [[ ${ek[i]} == subtitle ]] || continue
    for (( j = 1; j <= n; j++ )); do
      [[ ${ek[j]} == video ]] || continue
      b2=${eg[j]}; base=${eg[i]}
      if [[ ${base,,} == "${b2,,}" || ${base,,} == "${b2,,}".* ]]; then ef[i]=$j; break; fi
    done
  done
  man="$wd/W6W.MANIFEST"
  {
    echo "W6W-MANIFEST 1"
    echo "app=VidCompress $VERSION"
    echo "created=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "comment=$(w6w_enc "$W6W_COMMENT")"
    echo "count=$n"
    for (( i = 1; i <= n; i++ )); do
      printf 'E|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' "$i" "${ek[i]}" "${ee[i]}" "${es[i]}" "${ez[i]}" "${ed[i]}" "${ef[i]}" "${et[i]}" "${ep[i]}" "${en[i]}"
    done
  } > "$man"
  for (( i = 1; i <= n; i++ )); do fl+=("e$(printf '%03d' "$i")"); done
  info "Encrypting $n item(s) ..."
  local salt iv mac flag=2 iters=$W6W_ITER
  local -a ps=()
  [[ $mode == P ]] && { flag=3; iters=600000; }
  salt=$(w6w_hex_rand 16); iv=$(w6w_hex_rand 16)
  if [[ ${#salt} -ne 32 || ${#iv} -ne 32 ]]; then err "Could not get random bytes (/dev/urandom)."; rm -rf -- "$wd"; return 1; fi
  w6w_derive "$salt" "$iters" || { err "Key derivation failed."; rm -rf -- "$wd"; return 1; }
  mkdir -p -- "$(dirname -- "$out")"
  {
    printf 'W6W1%s' "$mode"; w6w_hex2bin "0$flag"; printf '\0\0'
    w6w_hex2bin "$salt"; w6w_hex2bin "$iv"
  } > "$out.part"
  spin_start "encrypting"
  ( cd "$wd" && tar -chf - W6W.MANIFEST "${fl[@]}" ) | openssl enc -aes-256-cbc -K "$W6W_KEY" -iv "$iv" >> "$out.part"
  ps=("${PIPESTATUS[@]}")
  spin_stop
  if (( ps[0] != 0 || ps[1] != 0 )); then
    err "Packing failed (archiver exit ${ps[0]}, encryption exit ${ps[1]}) - nothing was written."
    rm -rf -- "$wd" "$out.part"; return 1
  fi
  mac=$(openssl dgst -sha256 -mac HMAC -macopt "hexkey:$W6W_MK" -binary < "$out.part" | od -An -v -tx1 | tr -d ' \n')
  if [[ ${#mac} -ne 64 ]]; then err "Could not compute the integrity code."; rm -rf -- "$wd" "$out.part"; return 1; fi
  w6w_hex2bin "$mac" >> "$out.part"
  rm -rf -- "$wd"
  mv -f -- "$out.part" "$out"
  info "Checking the new file ..."
  if ! w6w_verify_pack "$out" "$n"; then
    err "Self-check FAILED: the new .w6w does not open correctly. It was deleted (your original files are untouched)."
    rm -f -- "$out"; return 1
  fi
  ok "Created: $(pretty "$out")  ($n items, $(human "$(fsize "$out")"), $( [[ $mode == D ]] && echo "locked to this phone's key [$(w6w_fp "$W6W_DEVKEY")]" || echo "password protected" ))"
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$out" >/dev/null 2>&1 & }
  return 0
}

# ---------------------------------------------------------------- read the contents
w6w_load() {   # $1 file (already unlocked) -> W_* arrays
  local man line i F mode
  local -a P
  man=$(w6w_stream "$1" 2>/dev/null | tar -xOf - W6W.MANIFEST --occurrence=1 2>/dev/null)
  [[ $man == W6W-MANIFEST* ]] || { err "Cannot read the contents (wrong key, or damaged file)."; return 1; }
  W_KIND=(); W_EXT=(); W_STORED=(); W_SIZE=(); W_DUR=(); W_FOR=(); W_MT=(); W_DETAIL=(); W_NAME=(); W_N=0; W_CREATED=""; W_COMMENT_TXT=""
  # The manifest is DATA FROM A FILE (maybe someone else's). Numbers end up in bash arithmetic, which would RUN a text like
  # a[$(command)] - so every field is checked before it is used, and control characters are removed from the texts.
  while IFS= read -r line; do
    case $line in
      created=*) W_CREATED=${line#created=}; W_CREATED=${W_CREATED//[^0-9A-Za-z:._-]/};;
      comment=*) W_COMMENT_TXT=$(w6w_dec "${line#comment=}"); W_COMMENT_TXT=${W_COMMENT_TXT//[[:cntrl:]]/};;
      E\|*)
        IFS='|' read -ra P <<<"$line"
        i=${P[1]-}
        [[ $i =~ ^[1-9][0-9]{0,4}$ && ${P[2]-} =~ ^(video|image|audio|subtitle|text|script|document|archive|other)$ \
           && ${P[4]-} =~ ^(raw|xz)$ && ${P[5]-} =~ ^[0-9]{1,15}$ && ${P[6]-} =~ ^([0-9]{1,12}(\.[0-9]{1,9})?)?$ \
           && ${P[7]-} =~ ^(0|[1-9][0-9]{0,4})$ && ${P[8]-} =~ ^-?[0-9]{1,15}$ ]] \
          || { err "The list of contents is damaged or has been tampered with - refusing to open this file."; W_N=0; return 1; }
        W_KIND[i]=${P[2]}; W_EXT[i]=${P[3]//[^A-Za-z0-9_+-]/}; W_STORED[i]=${P[4]}; W_SIZE[i]=${P[5]}; W_DUR[i]=${P[6]}
        W_FOR[i]=${P[7]}; W_MT[i]=${P[8]}
        W_DETAIL[i]=$(w6w_dec "${P[9]-}"); W_DETAIL[i]=${W_DETAIL[i]//[[:cntrl:]]/}
        W_NAME[i]=$(w6w_dec "${P[10]-}");  W_NAME[i]=${W_NAME[i]//[[:cntrl:]]/}
        (( i > W_N )) && W_N=$i;;
    esac
  done <<<"$man"
  (( W_N > 0 ))
}
w6w_show() {   # $1 file (loaded)
  local i mode
  mode=$(head -c 5 -- "$1" | tail -c 1)
  printf '\n%s== %s ==%s\n' "$C_B" "$(basename -- "$1")" "$C_0"
  printf '  %s%d item(s) | created %s | %s%s\n' "$C_D" "$W_N" "${W_CREATED:-?}" "$( [[ $mode == D ]] && echo "device key" || echo "password")" "$C_0"
  [[ -n $W_COMMENT_TXT ]] && printf '  %s"%s"%s\n' "$C_D" "$W_COMMENT_TXT" "$C_0"
  echo
  for (( i = 1; i <= W_N; i++ )); do
    [[ -n ${W_KIND[i]-} ]] || continue
    printf ' %2d) %-8s %-5s %9s  %s\n' "$i" "$(w6w_label "${W_KIND[i]}")" "${W_EXT[i]}" "$(human "${W_SIZE[i]}")" "$(trunc "${W_NAME[i]}")"
    printf '      %s%s%s%s%s\n' "$C_D" "${W_DETAIL[i]}" "$( [[ ${W_DUR[i]} != 0 && -n ${W_DUR[i]} ]] && printf ' | %s' "$(fmt_time "${W_DUR[i]}")" )" "$( (( ${W_FOR[i]:-0} > 0 )) && printf ' | subtitle for #%s' "${W_FOR[i]}" )" "$C_0"
  done
}

# ---------------------------------------------------------------- extract / convert / play
w6w_take() { spin_start "decrypting"; w6w_take_run "$@"; local rc=$?; spin_stop; return $rc; }
w6w_take_run() {   # $1 file  $2 workdir  $3.. indexes (none = every item of the manifest) -> 0 only if each was extracted as a regular file
  local f=$1 wd=$2 i m ok=1
  local -a want=() names=()
  shift 2
  want=("$@")
  if (( ${#want[@]} == 0 )); then for (( i = 1; i <= W_N; i++ )); do want+=("$i"); done; fi
  for i in "${want[@]}"; do names+=("e$(printf '%03d' "$i")"); done
  # only the named members are taken - anything else in the archive is ignored
  w6w_stream "$f" 2>/dev/null | tar -xf - -C "$wd" --occurrence=1 --no-same-owner --no-same-permissions "${names[@]}" 2>/dev/null
  for m in "${names[@]}"; do
    if [[ -L $wd/$m || ! -f $wd/$m ]]; then rm -rf -- "$wd/$m"; ok=0; fi     # missing, link or special file: refuse
  done
  (( ok ))
}
w6w_restore() {   # $1 workdir $2 index $3 destdir -> W_OUT (real file with its original name, decompressed)
  local wd=$1 i=$2 dest=$3 nm base ext tmp
  local e="$wd/e$(printf '%03d' "$i")"
  [[ -e $e ]] || return 1
  nm=${W_NAME[i]##*/}; nm=$(printf '%s' "$nm" | tr -d '[:cntrl:]'); nm=${nm:0:200}
  case $nm in ""|.|..) nm="item$i.${W_EXT[i]}";; esac
  base=${nm%.*}; ext=${nm##*.}; [[ $nm == *.* ]] || ext=""
  mkdir -p -- "$dest"
  W_OUT=$(unique_file "$dest" "$base" "${ext:-bin}")
  [[ -z $ext ]] && W_OUT=${W_OUT%.bin}
  if [[ ${W_STORED[i]} == xz ]]; then xz -dc -- "$e" > "$W_OUT"; else cp -f -- "$e" "$W_OUT"; fi
  rm -f -- "$e"
  [[ -s $W_OUT ]] || [[ ${W_SIZE[i]} == 0 ]] || return 1
  [[ ${W_MT[i]} =~ ^[0-9]+$ ]] && touch -d "@${W_MT[i]}" -- "$W_OUT" 2>/dev/null
  return 0
}
w6w_extract() {   # $1 file $2 destdir  [indexes...] -> 0 only if every requested item was restored
  local f=$1 dest=$2 wd i c=0 bad=0
  local -a want=()
  shift 2
  want=("$@")
  wd=$(mktemp -d) || return 1
  if ! w6w_take "$f" "$wd" "${want[@]}"; then warn "Some items could not be read from the archive."; bad=1; fi
  if (( ${#want[@]} == 0 )); then for (( i = 1; i <= W_N; i++ )); do want+=("$i"); done; fi
  for i in "${want[@]}"; do
    if w6w_restore "$wd" "$i" "$dest"; then ok "$(printf '%-8s' "$(w6w_label "${W_KIND[i]}")") -> $(pretty "$W_OUT")"; c=$(( c + 1 ))
    else warn "Item $i could not be restored."; bad=1; fi
  done
  rm -rf -- "$wd"
  info "$c item(s) extracted to $(pretty "$dest")"
  (( bad == 0 ))
}
w6w_convert_one() {   # $1 file path  $2 kind  $3 target ext ("" = keep)  $4 destdir  $5 subtitle path ("" none) -> W_OUT
  local f=$1 kind=$2 to=${3,,} dest=$4 sub=${5:-} base out dur sc
  local -a a=() ar=()
  base=${f##*/}; base=${base%.*}
  case $kind in
    video)
      case $to in mp4|mkv|webm|mov|avi|ts) ;; "") to=mkv;; *) return 1;; esac
      out=$(unique_file "$dest" "$base" "$to")
      ar=(-i "$f"); [[ -n $sub ]] && ar+=(-i "$sub")
      probe "$f" >/dev/null 2>&1; dur=$DUR
      a=(-map 0:v:0 -map '0:a?')
      [[ -n $sub ]] && a+=(-map 1:0)
      case $to in
        mkv) a+=(-c copy); [[ -n $sub ]] && { case ${sub##*.} in ass|ssa) sc=ass;; *) sc=srt;; esac; a+=(-c:s "$sc"); };;
        mp4|mov)
          case $SRC_VCODEC in h264|hevc|av1) a+=(-c:v copy);; *) a+=(-c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p);; esac
          case $SRC_ACODEC in aac|mp3|ac3|eac3|"") a+=(-c:a copy);; *) a+=(-c:a aac -b:a 160k);; esac
          [[ -n $sub ]] && a+=(-c:s mov_text); [[ $to == mp4 ]] && a+=(-movflags +faststart);;
        webm)
          case $SRC_VCODEC in vp8|vp9|av1) a+=(-c:v copy);; *) a+=(-c:v libvpx-vp9 -b:v 0 -crf 33 -row-mt 1 -deadline good -cpu-used 4);; esac
          case $SRC_ACODEC in opus|vorbis|"") a+=(-c:a copy);; *) a+=(-c:a libopus -b:a 96k);; esac
          [[ -n $sub ]] && a+=(-c:s webvtt);;
        avi|ts)
          a+=(-c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p -c:a "$(have_enc libmp3lame && echo libmp3lame || echo aac)" -b:a 160k -sn);;
      esac
      EDUR=$dur
      run_ffmpeg "convert" 1 1 "${ar[@]}" "${a[@]}" -max_muxing_queue_size 4096 "$out" || { rm -f -- "$out"; return 1; }
      W_OUT=$out;;
    image)
      case $to in jpg|jpeg|png|webp) ;; "") w6w_copy_to "$f" "$dest"; return 0;; *) return 1;; esac
      out=$(unique_file "$dest" "$base" "$to")
      ffmpeg -nostdin -v error -y -i "$f" -frames:v 1 -update 1 "$out" 2>>"$LOG" && [[ -s $out ]] || { rm -f -- "$out"; return 1; }
      W_OUT=$out;;
    audio)
      case $to in mp3|m4a|opus|wav|flac) ;; "") w6w_copy_to "$f" "$dest"; return 0;; *) return 1;; esac
      out=$(unique_file "$dest" "$base" "$to")
      case $to in
        mp3) ar=(-c:a libmp3lame -b:a 192k);; m4a) ar=(-c:a aac -b:a 160k);; opus) ar=(-c:a libopus -b:a 96k);; wav) ar=(-c:a pcm_s16le);; flac) ar=(-c:a flac);;
      esac
      ffmpeg -nostdin -v error -y -i "$f" -vn "${ar[@]}" "$out" 2>>"$LOG" && [[ -s $out ]] || { rm -f -- "$out"; return 1; }
      W_OUT=$out;;
    subtitle)
      case $to in srt|vtt|ass) ;; "") w6w_copy_to "$f" "$dest"; return 0;; *) return 1;; esac
      out=$(unique_file "$dest" "$base" "$to")
      ffmpeg -nostdin -v error -y -i "$f" "$out" 2>>"$LOG" && [[ -s $out ]] || { rm -f -- "$out"; return 1; }
      W_OUT=$out;;
    *) w6w_copy_to "$f" "$dest";;      # text, scripts, documents, archives, other files: restored as they are
  esac
  return 0
}
w6w_copy_to() {   # $1 file  $2 destdir -> W_OUT (same name, never overwrites)
  local n=${1##*/} base ext
  n=$(printf '%s' "$n" | tr -d '[:cntrl:]'); case $n in ""|.|..) n="item";; esac
  base=${n%.*}; ext=${n##*.}; [[ $n == *.* ]] || ext=""
  W_OUT=$(unique_file "$2" "$base" "${ext:-bin}")
  [[ -z $ext ]] && W_OUT=${W_OUT%.bin}
  cp -f -- "$1" "$W_OUT"
}
w6w_convert() {   # $1 file $2 destdir $3 target ("" = natural defaults) [indexes...]
  local f=$1 dest=$2 to=$3 wd i k c=0 skipped=0 tmpd sub s
  local -a want=()
  shift 3
  want=("$@")
  wd=$(mktemp -d) || return 1; tmpd=$(mktemp -d) || return 1
  w6w_take "$f" "$wd" "${want[@]}" || warn "Some items could not be read from the archive."
  if (( ${#want[@]} == 0 )); then for (( i = 1; i <= W_N; i++ )); do want+=("$i"); done; fi
  mkdir -p -- "$dest"
  # linked subtitles are restored first, then muxed into their video
  for i in "${want[@]}"; do
    if w6w_restore "$wd" "$i" "$tmpd"; then W_RES[i]=$W_OUT; fi
  done
  for i in "${want[@]}"; do
    [[ -n ${W_RES[i]-} ]] || continue
    k=${W_KIND[i]}
    if [[ $k == subtitle ]] && (( ${W_FOR[i]:-0} > 0 )) && [[ -n ${W_RES[${W_FOR[i]}]-} ]] && [[ -z $to || $to == mp4 || $to == mkv || $to == webm || $to == mov ]]; then
      continue    # goes inside its video below
    fi
    sub=""
    if [[ $k == video ]]; then
      for (( s = 1; s <= W_N; s++ )); do
        [[ ${W_KIND[s]-} == subtitle && ${W_FOR[s]:-0} == "$i" && -n ${W_RES[s]-} ]] && { sub=${W_RES[s]}; break; }
      done
    fi
    if w6w_convert_one "${W_RES[i]}" "$k" "$to" "$dest" "$sub"; then
      ok "$(printf '%-8s' "$(w6w_label "$k")") -> $(pretty "$W_OUT")${sub:+  (+ subtitle inside)}"; c=$(( c + 1 ))
    else
      # this target does not fit this kind: keep the original format
      if w6w_convert_one "${W_RES[i]}" "$k" "" "$dest" "$sub"; then ok "$(printf '%-8s' "$(w6w_label "$k")") -> $(pretty "$W_OUT")  (kept as is)"; c=$(( c + 1 ))
      else warn "Item $i ($k) could not be converted."; skipped=$(( skipped + 1 )); fi
    fi
  done
  rm -rf -- "$wd" "$tmpd"; W_RES=()
  info "$c item(s) written to $(pretty "$dest")"
  (( skipped == 0 ))
}
declare -a W_RES=()
w6w_play() {   # $1 file (loaded) $2 index -> view / play one item without leaving a decrypted copy behind
  local f=$1 i=$2 wd pd rest s sub="" out
  [[ -n ${W_KIND[i]-} ]] || { err "No item $i."; return 1; }
  wd=$(mktemp -d) || return 1
  w6w_take "$f" "$wd" "$i"
  case ${W_KIND[i]} in
    text|script|subtitle)
      if w6w_restore "$wd" "$i" "$wd/out"; then
        printf '\n%s--- %s ---%s\n' "$C_B" "${W_NAME[i]}" "$C_0"
        if [[ -t 1 ]] && command -v less >/dev/null 2>&1 && (( $(wc -l < "$W_OUT") > 40 )); then less -- "$W_OUT"; else head -n 200 -- "$W_OUT"; fi
      fi;;
    video|image|audio)
      if [[ -d $HOME/storage/shared ]]; then pd="$HOME/storage/shared/.w6w_play"; else pd=${TMPDIR:-/tmp}/.w6w_play; fi
      mkdir -p -- "$pd"; : > "$pd/.nomedia"
      if w6w_restore "$wd" "$i" "$pd"; then
        out=$W_OUT
        if [[ ${W_KIND[i]} == video ]]; then
          for (( s = 1; s <= W_N; s++ )); do
            if [[ ${W_KIND[s]-} == subtitle && ${W_FOR[s]:-0} == "$i" ]]; then
              w6w_take "$f" "$wd" "$s"; w6w_restore "$wd" "$s" "$wd/sub" && sub=$W_OUT; break
            fi
          done
          if [[ -n $sub ]]; then
            local mux="$pd/play_$$.mkv" sc=srt; [[ ${sub##*.} == ass || ${sub##*.} == ssa ]] && sc=ass
            if ffmpeg -nostdin -v error -y -i "$out" -i "$sub" -map 0 -map 1:0 -c copy -c:s "$sc" "$mux" 2>>"$LOG" && [[ -s $mux ]]; then rm -f -- "$out"; out=$mux; fi
          fi
        fi
        if command -v termux-open >/dev/null 2>&1; then
          termux-open "$out" || warn "Could not open it with an app."
          info "Opened. The temporary decrypted copy is deleted when you press Enter."
          read -r -p "Press Enter when you are done ... " rest || true
        else
          warn "termux-open is missing (pkg install termux-tools). Decrypted copy: $out"
          read -r -p "Press Enter to delete it ... " rest || true
        fi
        rm -f -- "$out" "$pd"/play_$$.mkv
      fi;;
    *) warn "A ${W_KIND[i]} item cannot be played - use extract.";;
  esac
  rm -rf -- "$wd"
  return 0
}

# ---------------------------------------------------------------- key management
w6w_key_cmd() {   # show | export | import HEX | new
  w6w_have_tools || return 1
  case ${1:-show} in
    show)   w6w_device_key
            printf 'Device key fingerprint: %s  (the key stays on this phone: %s)\n' "$(w6w_fp "$W6W_DEVKEY")" "$(pretty "$CONF_DIR/w6w.key")"
            printf 'Files packed in device mode open ONLY with this key. Back it up: vc --w6w key export\n';;
    export) w6w_device_key
            warn "Anyone with this text can open your device-mode .w6w files. Keep it secret."
            printf '%s\n' "$W6W_DEVKEY";;
    import) [[ ${2:-} =~ ^[0-9a-fA-F]{64}$ ]] || { err "Give the 64-character hex key."; return 1; }
            mkdir -p "$CONF_DIR"
            local had=0; [[ -s $CONF_DIR/w6w.key ]] && { had=1; cp -f -- "$CONF_DIR/w6w.key" "$CONF_DIR/w6w.key.bak"; }
            ( umask 077; printf '%s' "${2,,}" > "$CONF_DIR/w6w.key" ); ok "Key imported.$( (( had )) && echo ' (the old one is kept as w6w.key.bak)')";;
    new)    warn "A NEW key makes every device-mode .w6w made so far unreadable (unless you keep a backup)."
            if is_tty && ! yesno "Create a new key?" n; then return 1; fi
            [[ -s $CONF_DIR/w6w.key ]] && cp -f -- "$CONF_DIR/w6w.key" "$CONF_DIR/w6w.key.bak"
            ( umask 077; w6w_hex_rand 32 > "$CONF_DIR/w6w.key" ); ok "New key created (old one kept as w6w.key.bak).";;
    *) err "Use: key show | export | import HEX | new"; return 1;;
  esac
}

# ---------------------------------------------------------------- menus & CLI
w6w_find_files() {   # newest .w6w files on the phone -> W_FOUND
  local root line
  W_FOUND=()
  fv_root; root=$FV_ROOT
  while IFS= read -r line; do [[ -n $line ]] && W_FOUND+=("${line#*$'\t'}"); done < <(find -H "$root" -maxdepth 9 \( -name '.*' -o -iname cache -o -path '*/Android/data' \) -prune -o -type f -iname '*.w6w' -printf '%T@\t%p\n' 2>/dev/null | sort -rn | head -n 30)
}
w6w_pick_file() {   # -> PICK_RESULT
  local i ans
  PICK_RESULT=""
  w6w_find_files
  if (( ${#W_FOUND[@]} )); then
    echo " .w6w files found on your phone:"
    for i in "${!W_FOUND[@]}"; do printf ' %2d) %8s  %s\n' $(( i + 1 )) "$(human "$(fsize "${W_FOUND[i]}")")" "$(trunc "$(pretty "${W_FOUND[i]}")")"; done
  else echo " (no .w6w file found - type a path)"; fi
  ans=$(ask "Number or path" "")
  [[ -n $ans ]] || return 1
  if [[ $ans =~ ^[0-9]+$ ]] && (( ans >= 1 && ans <= ${#W_FOUND[@]} )); then PICK_RESULT=${W_FOUND[ans-1]}
  else ans=${ans/#\~/$HOME}; [[ -f $ans ]] && PICK_RESULT=$(readlink -f -- "$ans"); fi
  [[ -n $PICK_RESULT ]] || { warn "Not found."; return 1; }
}
w6w_open_flow() {   # $1 file: look inside, then play / extract / convert
  local f=$1 c a dest
  w6w_unlock "$f" || return 1
  w6w_load "$f" || return 1
  while true; do
    w6w_show "$f"
    echo
    echo " number = play / view that item     x = extract all"
    echo " c = convert all (video->mp4 ...)   e N = extract item N     b = back"
    read -r -p "> " c || return 0
    case ${c,,} in
      b|"") return 0;;
      x) dest=$(ask "Extract into folder" "$(dirname -- "$f")/$(basename -- "${f%.*}")_extracted"); dest=${dest/#\~/$HOME}; w6w_extract "$f" "$dest"; pause;;
      c) a=$(ask "Convert to (mp4 / mkv / webm, jpg / png / webp, mp3 / m4a / opus, srt / vtt - blank = natural)" "")
         dest=$(ask "Write into folder" "$(dirname -- "$f")/$(basename -- "${f%.*}")_converted"); dest=${dest/#\~/$HOME}
         w6w_convert "$f" "$dest" "$a"; pause;;
      e\ *) a=${c#e }; if [[ $a =~ ^[0-9]+$ ]]; then dest=$(dirname -- "$f")/$(basename -- "${f%.*}")_extracted; w6w_extract "$f" "$dest" "$a"; fi; pause;;
      *) if [[ $c =~ ^[0-9]+$ ]]; then w6w_play "$f" "$c"; fi;;
    esac
  done
}
w6w_pack_flow() {   # interactive: pick files, options, create
  local out p ans first
  local -a extra=()
  w6w_have_tools || { pause; return 1; }
  printf '\n%s== Pack into .w6w ==%s\n' "$C_B" "$C_0"
  info "Pick videos below (a = all). Then you can add ANY other file or folder: pictures, text, scripts, subtitles ..."
  find_videos multi
  while true; do
    p=$(ask "Add a file or folder (blank = done)" "")
    [[ -n $p ]] || break
    p=${p/#\~/$HOME}
    if [[ -e $p ]]; then extra+=("$p"); ok "Added: $p"; else warn "Not found: $p"; fi
  done
  if (( ${#SELECTED[@]} + ${#extra[@]} == 0 )); then warn "Nothing chosen."; pause; return 1; fi
  first=${SELECTED[0]:-${extra[0]}}
  out=$(ask "Name of the .w6w file" "$(dirname -- "$first")/$(basename -- "${first%.*}").w6w")
  out=${out/#\~/$HOME}
  if yesno "Squeeze first (shrinks videos with your current preset, pictures to WebP, audio to Opus)?" n; then W6W_SQUEEZE=1; else W6W_SQUEEZE=0; fi
  echo " 1) lock to THIS phone (device key - nothing else can open it)"
  echo " 2) password (can be opened on another phone that has vc)"
  ans=$(ask "Choose" "1")
  [[ $ans == 2 ]] && W6W_PWMODE=1 || W6W_PWMODE=0
  W6W_COMMENT=$(ask "Note inside the file (optional)" "")
  w6w_pack "$out" "${SELECTED[@]}" "${extra[@]}"
  pause
}
w6w_menu() {
  local c f
  while true; do
    clear_screen
    ui_title "W6W vault"
    printf '  %sOne encrypted file for videos, pictures, audio, text, scripts, subtitles...%s\n\n' "$C_D" "$C_0"
    echo " 1) Pack files into a .w6w"
    echo " 2) Open a .w6w (look inside, play, extract, convert)"
    echo " 3) Key & security"
    echo " b) Back"
    read -r -p "> " c || return
    case $c in
      1) w6w_pack_flow;;
      2) if w6w_pick_file; then w6w_open_flow "$PICK_RESULT"; fi;;
      3) clear_screen; w6w_key_cmd show; echo
         echo " e) export the key (backup)   n) create a NEW key   b) back"
         read -r -p "> " c || return
         case $c in e|E) w6w_key_cmd export;; n|N) w6w_key_cmd new;; esac
         pause;;
      b|B|"") return;;
    esac
  done
}
w6w_cli() {   # vc --w6w  pack|info|extract|convert|play|key|list ...
  local cmd=${1:-} f dest idx
  shift || true
  dest=${OUTDIR:-}
  case $cmd in
    pack)    (( $# >= 2 )) || { err "Usage: vc --w6w pack OUT.w6w FILE|FOLDER ... [--squeeze] [--password] [--comment TEXT]"; return 1; }
             w6w_pack "$@";;
    info|ls) f=${1:-}; [[ -f $f ]] || { err "Usage: vc --w6w info FILE.w6w"; return 1; }
             w6w_unlock "$f" || return 1; w6w_load "$f" || return 1; w6w_show "$f";;
    verify)  f=${1:-}; [[ -f $f ]] || { err "Usage: vc --w6w verify FILE.w6w"; return 1; }
             w6w_unlock "$f" && ok "Integrity OK - key accepted, nothing was changed.";;
    extract) f=${1:-}; [[ -f $f ]] || { err "Usage: vc --w6w extract FILE.w6w [-o DIR] [N ...]"; return 1; }
             shift; w6w_unlock "$f" || return 1; w6w_load "$f" || return 1
             [[ -n $dest ]] || dest=$(dirname -- "$f")/$(basename -- "${f%.*}")_extracted
             w6w_extract "$f" "$dest" "$@";;
    convert) f=${1:-}; [[ -f $f ]] || { err "Usage: vc --w6w convert FILE.w6w [--to FMT] [-o DIR] [N ...]"; return 1; }
             shift; w6w_unlock "$f" || return 1; w6w_load "$f" || return 1
             [[ -n $dest ]] || dest=$(dirname -- "$f")/$(basename -- "${f%.*}")_converted
             w6w_convert "$f" "$dest" "$W6W_TO" "$@";;
    play)    f=${1:-}; idx=${2:-1}; [[ -f $f ]] || { err "Usage: vc --w6w play FILE.w6w [N]"; return 1; }
             w6w_unlock "$f" || return 1; w6w_load "$f" || return 1; w6w_play "$f" "$idx";;
    key)     w6w_key_cmd "$@";;
    list|find) w6w_find_files; printf '%s\n' "${W_FOUND[@]}";;
    *)       err "Usage: vc --w6w pack | info | verify | extract | convert | play | key | list"; return 1;;
  esac
}


# ================================================================ LOGO REMOVER (v3.3)
# vc --delogo FILE ...    finds logos / watermarks by itself and paints them out.
#   TYPE fixed   (default) the logo never moves.
#   TYPE moving  the logo changes place or comes and goes (hops between corners, shows up now and then).
#                The video is scanned window by window; places that repeat become numbered logos,
#                each with the time spans in which it is there (jump times are refined by testing).
#                Honest limit: a logo has to stay put for a couple of seconds at a time. One that
#                glides continuously across the picture cannot be separated from the scene by this method.
#   1. DETECT  frames -> per-pixel MEDIAN (the moving picture melts away, a fixed logo stays sharp)
#              -> edges of brightness AND colour -> compact clusters of strong edges -> a mask
#              that follows the logo's real outline.
#   2. FILL    delogo-style interpolation -> light blur -> grain / texture copied from the SAME
#              frame right next to the logo -> feathered blend. Only small areas are processed.
#   3. REVIEW  the preview picture marks every logo with a red box and a NUMBER. Type the number
#              to grow / shrink / move the box, re-check that spot finer, set its time span or delete it.
# Honest limit: smooth / blurry / grainy backgrounds come out (almost) perfect; a big logo over
# sharp, detailed content cannot be rebuilt exactly by any filter (only AI inpainting can).
LOGO_MODE=0; LOGO_SENS=normal; LOGO_FILL=smart; LOGO_PREVIEW=0; LOGO_DETECT_ONLY=0; LOGO_SAMPLES=25
LOGO_CONFIRM=0; LOGO_TEX_CLIP=40; LOGO_TEX_K=1.0; LOGO_KEEPEXT=1; LOGO_OVERLAP=50; LOGO_AUTOREFINE=1; LOGO_FASTSEEK=""; LOGO_EDGEFPS=12; LG_QUIET=0; LG_PS=""; LG_EDGE=0; LG_EDGE_FAR=0
LOGO_DEBUG=${LOGO_DEBUG:-0}; LOGO_TYPE=fixed; LOGO_WINDOW=3; LOGO_MAXWIN=90; LOGO_AUTOOPEN=1; LOGO_FINE=0
declare -a LOGO_BOXES=()
LGD=""; LG_N=0; LG_FW=0; LG_FH=0; LG_GOT=0; LOGO_GRAPH=""; LOGO_PREVIEW_FILE=""; LG_PV=0; LG_FROM=0; LG_TO=0; LG_PREV=""
declare -A FF_FILT=()
declare -a LG_BX=() LG_BY=() LG_BW=() LG_BH=() LG_MODE=() LG_SRC=() LG_T=() LG_EF=() LG_AB=() LG_RX=() LG_RY=() LG_RW=() LG_RH=() LG_DX=() LG_DY=() LG_USE=()
declare -a DT_X0=() DT_Y0=() DT_X1=() DT_Y1=() DT_C=()
DT_N=0; DT_T=0

have_filter() {   # $1 filter name -> 0 when this ffmpeg has it. Asked directly (-h filter=NAME): the table printed by
                  # "ffmpeg -filters" is laid out differently from one ffmpeg version to the next.
  local n=$1
  if [[ -z ${FF_FILT[$n]-} ]]; then
    if ffmpeg -hide_banner -h "filter=$n" 2>&1 | grep -qE "^Filter $n( |$)"; then FF_FILT[$n]=1; else FF_FILT[$n]=0; fi
  fi
  [[ ${FF_FILT[$n]} == 1 ]]
}
logo_caps() {   # 0 = this ffmpeg can detect + remove logos
  local f miss=""
  # safety net: if even "crop" is reported missing, the check itself does not work on this build - go on, ffmpeg will say what is really wrong
  have_filter crop || { warn "Could not check this ffmpeg's filters - trying anyway."; return 0; }
  for f in overlay split lut dilation sobel tmedian extractplanes blend scale drawbox hstack vstack; do have_filter "$f" || miss+=" $f"; done
  if [[ $LOGO_FILL == box ]]; then have_filter delogo || miss+=" delogo"
  else for f in removelogo alphamerge movie gblur; do have_filter "$f" || miss+=" $f"; done
       [[ $LOGO_FILL == smart ]] && { have_filter delogo || miss+=" delogo"; }; fi
  if [[ -n $miss ]]; then err "This ffmpeg build lacks the filter(s):${miss}  -  try: pkg upgrade ffmpeg"; return 1; fi
  return 0
}
logo_dims() {   # $1 src -> LG_FW LG_FH = frame size as the filters see it (rotation applied)
  local o k v w="" h="" rot=0
  o=$(ffprobe -v error -select_streams v:0 -show_entries 'stream=width,height:stream_tags=rotate:stream_side_data=rotation' -of default=nw=1 -- "$1" 2>/dev/null) || return 1
  while IFS='=' read -r k v; do
    case $k in
      width) w=$v;; height) h=$v;;
      rotation|TAG:rotate) v=${v%%.*}; [[ $v =~ ^-?[0-9]+$ ]] && rot=$v;;
    esac
  done <<<"$o"
  [[ $w =~ ^[0-9]+$ && $h =~ ^[0-9]+$ ]] || return 1
  rot=${rot#-}; rot=$(( rot % 180 ))
  if (( rot == 90 )); then LG_FW=$h; LG_FH=$w; else LG_FW=$w; LG_FH=$h; fi
  (( LG_FW >= 64 && LG_FH >= 64 ))
}
logo_adims() {   # -> AW AH (even) : the size the detector works at
  local lim=320
  (( LOGO_FINE )) && lim=480
  AW=$LG_FW; (( AW > lim )) && AW=$lim
  AH=$(( (LG_FH * AW + LG_FW / 2) / LG_FW )); (( AW % 2 )) && AW=$(( AW - 1 )); (( AH % 2 )) && AH=$(( AH + 1 ))
}
logo_times() {   # $1 n  $2 spec ("" = the whole range, or "a-b,c-d" seconds) -> n times spread over it, one per line
  # The FIRST time is the very first frame of the range (nothing is skipped at the start any more), the last one
  # sits just before the end. (Before 3.5.3 the samples began 3 % into the video and ended 3 % before its end.)
  awk -v n="$1" -v spec="$2" -v a="$LG_FROM" -v b="$LG_TO" 'BEGIN{
    if (spec == "") { segs = 1; sa[1] = a; sb[1] = b }
    else { segs = split(spec, parts, ","); for (i = 1; i <= segs; i++) { split(parts[i], ab, "-"); sa[i] = ab[1] + 0; sb[i] = ab[2] + 0 } }
    tot = 0; for (i = 1; i <= segs; i++) tot += sb[i] - sa[i]
    if (tot <= 0) exit 1
    mg = 0.30; if (mg > tot * 0.02) mg = tot * 0.02
    for (k = 0; k < n; k++) {
      u = (n > 1 ? k / (n - 1) : 0) * (tot - mg)
      for (i = 1; i <= segs; i++) { l = sb[i] - sa[i]; if (u <= l || i == segs) { if (u > l) u = l; printf "%.3f\n", sa[i] + u; break } u -= l }
    }
  }'
}
logo_sample_at() {   # $1 src $2 out.raw $3 aw $4 ah $5 filter-prefix ("" or "crop=...,") ; times on stdin -> LG_GOT frames of yuv444p
  local src=$1 out=$2 aw=$3 ah=$4 pre=$5 t
  : > "$out"
  while read -r t; do
    # accurate seek: the frame really is the one at time t (the old keyframe-only seek could hand back a frame seconds earlier)
    ffmpeg -nostdin -v error ${LOGO_FASTSEEK:+-noaccurate_seek} -ss "$t" -i "$src" -frames:v 1 -an -sn -dn \
      -vf "${pre}scale=${aw}:${ah}:flags=area,format=yuv444p" -f rawvideo - >> "$out" 2>>"$LOG" || true
  done
  LG_GOT=$(( $(fsize "$out") / (aw * ah * 3) ))
}
logo_odd() {   # $1 raw $2 aw $3 ah -> keeps an ODD number of frames (the median needs it), LG_GOT = how many
  local fb=$(( $2 * $3 * 3 ))
  LG_GOT=$(( $(fsize "$1") / fb ))
  (( LG_GOT % 2 == 0 )) && LG_GOT=$(( LG_GOT - 1 ))
  (( LG_GOT >= 1 )) && head -c $(( LG_GOT * fb )) "$1" > "$1.t" && mv -f "$1.t" "$1"
}
logo_awk() {   # the connected-component finder (plain POSIX awk, also fine for mawk / gawk / busybox)
  cat <<'AWK'
{
  y = NR - 1
  if (y < AH) { for (x = 1; x <= AW; x++) if ($x > 0) { B[y * AW + x - 1] = 1; nb++ } }
  else        { yy = y - AH; for (x = 1; x <= AW; x++) if ($x > 0) D[yy * AW + x - 1] = 1 }
}
END {
  tot = AW * AH
  if (FILT == 1 && nb / tot > MAXON) { printf "STATIC %.3f\n", nb / tot; exit }
  minpix = tot * 0.0004; if (minpix < 18) minpix = 18
  n = 0; k = 0
  for (i = 0; i < tot; i++) {
    if (!(i in D) || (i in L)) continue
    n++; sp = 0; stk[sp++] = i; L[i] = n
    x0 = AW; y0 = AH; x1 = -1; y1 = -1; cnt = 0
    while (sp > 0) {
      p = stk[--sp]; px = p % AW; py = int(p / AW)
      if (p in B) { cnt++; if (px < x0) x0 = px; if (px > x1) x1 = px; if (py < y0) y0 = py; if (py > y1) y1 = py }
      for (dy = -1; dy <= 1; dy++) {
        ny = py + dy; if (ny < 0 || ny >= AH) continue
        for (dx = -1; dx <= 1; dx++) {
          nx = px + dx; if (nx < 0 || nx >= AW) continue
          q = ny * AW + nx
          if ((q in D) && !(q in L)) { L[q] = n; stk[sp++] = q }
        }
      }
    }
    if (cnt < minpix || x1 < 0) continue
    w = x1 - x0 + 1; h = y1 - y0 + 1
    if (FILT == 1) {
      if (w > 0.6 * AW || h > 0.6 * AH || w * h > 0.22 * tot) continue
      if ((w > 0.30 * AW && h < 0.045 * AH) || (h > 0.30 * AH && w < 0.045 * AW)) continue   # long thin line: letterbox / UI border
      if (cnt / (w * h) < 0.07) continue                                                       # too sparse: noise, not a logo
    }
    k++; KC[k] = cnt; KX0[k] = x0; KY0[k] = y0; KX1[k] = x1; KY1[k] = y1; KL[k] = n
  }
  nk = 0
  for (r = 1; r <= MAXL; r++) {
    best = 0
    for (j = 1; j <= k; j++) if (!(j in used) && (best == 0 || KC[j] > KC[best])) best = j
    if (best == 0) break
    used[best] = 1; order[r] = best; nk = r
  }
  # shaped mask: fill every row between the first and last edge pixel of the logo
  for (r = 1; r <= nk; r++) {
    c = order[r]
    for (y = KY0[c]; y <= KY1[c]; y++) {
      mn = -1; mx = -1
      for (x = KX0[c]; x <= KX1[c]; x++) { p = y * AW + x; if ((p in B) && L[p] == KL[c]) { if (mn < 0) mn = x; mx = x } }
      if (mn >= 0) for (x = mn; x <= mx; x++) M[y * AW + x] = 1
    }
  }
  printf "P2\n%d %d\n255\n", AW, AH > PGM
  for (y = 0; y < AH; y++) {
    s = ""
    for (x = 0; x < AW; x++) s = s (((y * AW + x) in M) ? "255 " : "0 ")
    print s > PGM
  }
  close(PGM)
  if (nk == 0) print "NONE"
  for (r = 1; r <= nk; r++) { c = order[r]; printf "BOX %d %d %d %d %d\n", KX0[c], KY0[c], KX1[c], KY1[c], KC[c] }
}
AWK
}
logo_detect_core() {   # $1 tag $2 wd $3 raw (an ODD number of yuv444p frames) $4 frames $5 aw $6 ah [$7 filters 1|0] [$8 max logos]
  # -> DT_N + DT_X0/Y0/X1/Y1/C (analysis coordinates, strongest first), $wd/$tag.pgm (mask), $wd/$tag.e (edge picture), DT_T
  # rc 0 found, 1 none, 3 mostly static scene, 2 error
  local tag=$1 wd=$2 raw=$3 got=$4 aw=$5 ah=$6 filt=${7:-1} maxl=${8:-4} R fg T kind x0 y0 x1 y1 cnt
  DT_N=0; DT_X0=(); DT_Y0=(); DT_X1=(); DT_Y1=(); DT_C=()
  R=$(( (got - 1) / 2 ))
  # stage 1: edge strength of the median picture (brightness + both colour planes, strongest wins)
  fg="[0:v]tmedian=radius=$R,format=yuv444p,extractplanes=y+u+v[y][u][v];"   # N=2R+1 frames in -> the first output frame is the median of ALL of them
  fg+="[y]sobel,format=gray[ys];[u]sobel,format=gray[us];[v]sobel,format=gray[vs];"
  fg+="[ys][us]blend=all_mode=lighten[t];[t][vs]blend=all_mode=lighten,format=gray[ee]"
  ffmpeg -nostdin -v error -y -f rawvideo -pixel_format yuv444p -video_size "${aw}x${ah}" -framerate 1 -i "$raw" \
    -filter_complex "$fg" -map "[ee]" -frames:v 1 -f rawvideo -pix_fmt gray "$wd/$tag.e" 2>>"$LOG" || return 2
  [[ $(fsize "$wd/$tag.e") -eq $(( aw * ah )) ]] || return 2
  # the threshold follows THIS video's own noise level (smooth picture -> sensitive, noisy / detailed -> strict)
  T=$(od -An -v -tu1 -w"$aw" "$wd/$tag.e" | awk -v S="$LOGO_SENS" -v PCT="${LG_PCT:-0.95}" '
    { for (i = 1; i <= NF; i++) { h[$i + 0]++; n++ } }
    END { c = 0; p = 0; for (v = 0; v <= 255; v++) { c += h[v]; if (c >= PCT * n) { p = v; break } }
          t = 2 * p + 25; if (S == "low") t *= 1.3; else if (S == "high") t *= 0.75
          if (t < 50) t = 50; if (t > 240) t = 240; printf "%d", t }')
  [[ $T =~ ^[0-9]+$ ]] || T=170
  DT_T=$T
  # stage 2: threshold -> edge pixels (B) and their dilated cousins (D, which glue the letters of one logo together)
  ffmpeg -nostdin -v error -y -f rawvideo -pixel_format gray -video_size "${aw}x${ah}" -framerate 1 -i "$wd/$tag.e" \
    -filter_complex "[0:v]lut=y='if(gt(val\\,$T)\\,255\\,0)',split[bb][cc];[cc]dilation,dilation,dilation[dd]" \
    -map "[bb]" -frames:v 1 -f rawvideo -pix_fmt gray "$wd/$tag.b" -map "[dd]" -frames:v 1 -f rawvideo -pix_fmt gray "$wd/$tag.d" 2>>"$LOG" || return 2
  [[ $(fsize "$wd/$tag.b") -eq $(( aw * ah )) && $(fsize "$wd/$tag.d") -eq $(( aw * ah )) ]] || return 2
  [[ -s $wd/find.awk ]] || logo_awk > "$wd/find.awk"
  while IFS=' ' read -r kind x0 y0 x1 y1 cnt; do
    case $kind in
      STATIC) rm -f -- "$wd/$tag.b" "$wd/$tag.d"; return 3;;
      BOX)    DT_X0[DT_N]=$x0; DT_Y0[DT_N]=$y0; DT_X1[DT_N]=$x1; DT_Y1[DT_N]=$y1; DT_C[DT_N]=$cnt; DT_N=$(( DT_N + 1 ));;
    esac
  done < <( { cat "$wd/$tag.b" "$wd/$tag.d"; } | od -An -v -tu1 -w"$aw" | awk -v AW="$aw" -v AH="$ah" -v MAXON=0.12 -v MAXL="$maxl" -v FILT="$filt" -v PGM="$wd/$tag.pgm" -f "$wd/find.awk" )
  rm -f -- "$wd/$tag.b" "$wd/$tag.d"
  (( DT_N > 0 ))
}
logo_map() {   # analysis box ($1 x0 $2 y0 $3 x1 $4 y1, picture $5 aw $6 ah) inside the source region ($7 ox $8 oy $9 rw ${10} rh) -> MP_X MP_Y MP_W MP_H
  MP_X=$(( $7 + $1 * $9 / $5 )); MP_Y=$(( $8 + $2 * ${10} / $6 ))
  MP_W=$(( $7 + ($3 + 1) * $9 / $5 - MP_X )); MP_H=$(( $8 + ($4 + 1) * ${10} / $6 - MP_Y ))
  (( MP_W < 4 )) && MP_W=4; (( MP_H < 4 )) && MP_H=4
}
logo_add() {   # x y w h mode src times edgefile abox -> appends one logo
  local n=$LG_N
  LG_BX[n]=$1; LG_BY[n]=$2; LG_BW[n]=$3; LG_BH[n]=$4; LG_MODE[n]=$5; LG_SRC[n]=$6; LG_T[n]=$7; LG_EF[n]=${8:-}; LG_AB[n]=${9:-}
  LG_N=$(( n + 1 ))
}
logo_del() {   # $1 index
  local i
  for (( i = $1; i < LG_N - 1; i++ )); do
    LG_BX[i]=${LG_BX[i+1]}; LG_BY[i]=${LG_BY[i+1]}; LG_BW[i]=${LG_BW[i+1]}; LG_BH[i]=${LG_BH[i+1]}
    LG_MODE[i]=${LG_MODE[i+1]}; LG_SRC[i]=${LG_SRC[i+1]}; LG_T[i]=${LG_T[i+1]}; LG_EF[i]=${LG_EF[i+1]}; LG_AB[i]=${LG_AB[i+1]}
  done
  LG_N=$(( LG_N - 1 ))
}
logo_detect_fixed() { spin_start "finding logos"; logo_detect_fixed_run "$@"; local rc=$?; spin_stop; return $rc; }
logo_detect_fixed_run() {   # $1 src $2 wd -> instances ; rc 0 found, 1 none, 2 error
  local src=$1 wd=$2 i rc AW AH
  logo_adims
  info "  Looking for fixed logos ($LOGO_SAMPLES frames, from the very first frame to the end, sensitivity: $LOGO_SENS) ..."
  logo_sample_at "$src" "$wd/s.raw" "$AW" "$AH" "" < <(logo_times "$LOGO_SAMPLES" "")
  (( LG_GOT >= 9 )) || { err "Could not read enough frames from the video."; return 2; }
  logo_odd "$wd/s.raw" "$AW" "$AH"
  logo_detect_core f "$wd" "$wd/s.raw" "$LG_GOT" "$AW" "$AH" 1 6; rc=$?
  case $rc in
    2) err "Edge analysis failed (see the log)."; return 2;;
    3) warn "  The picture is mostly static (a still camera, slides, a screen recording): a fixed logo cannot be told apart from the scene."
       warn "  Give the logo's place yourself:  vc --delogo --logo-box X:Y:W:H FILE"; return 1;;
    1) return 1;;
  esac
  for (( i = 0; i < DT_N; i++ )); do
    logo_map "${DT_X0[i]}" "${DT_Y0[i]}" "${DT_X1[i]}" "${DT_Y1[i]}" "$AW" "$AH" 0 0 "$LG_FW" "$LG_FH"
    logo_add "$MP_X" "$MP_Y" "$MP_W" "$MP_H" shape "$wd/f.pgm" "" "$wd/f.e" "${DT_X0[i]} ${DT_Y0[i]} ${DT_X1[i]} ${DT_Y1[i]} $AW $AH"
  done
  rm -f -- "$wd/s.raw"
  LG_SRCVID=$src; LG_GAPS=0; LG_NOREF=""
  if (( LOGO_AUTOREFINE )); then       # tighten every box / outline at (nearly) full resolution
    info "  Sharpening the outline of $LG_N logo(s) at full resolution ..."
    for (( i = 0; i < LG_N; i++ )); do logo_autorefine "$i" "$src"; done
  fi
  logo_check_start "$src"          # after the sharpening: the search then uses the tight outline
  return 0
}

# ------------------------------------------------------------ the same logo somewhere else (3.8.2)
# The window scan judges every picture as a whole, so a logo can be missed where the scene around it is busy or bright - typically
# the first seconds, before it hops to the place where it is found. Its outline is known by then: look for THAT outline in every
# stretch of time in which no logo is on.
logo_match_awk() {
  cat <<'MATCH_AWK'
# match.awk - where else is this logo? template = the box of a found logo inside its edge picture; search = another edge picture.
#   files (od -An -v -tu1 -w AW): 1st the template picture, 2nd the search picture.  -v AW AH X0 Y0 X1 Y1 (box, inclusive)
#   output: "x y score" (top-left of the best place, -1..1)
function down(P, W, D, w, h, F,    x, y, i, j, s) { for (y = 0; y < h; y++) for (x = 0; x < w; x++) { s = 0; for (j = 0; j < F; j++) for (i = 0; i < F; i++) s += P[(y * F + j) * W + x * F + i]; D[y * w + x] = s / (F * F) } }
function ncc(S, W, ox, oy, n, TO, TV, tm, tn,    k, v, s, ss, st, vs) {
  s = 0; ss = 0; st = 0
  for (k = 0; k < n; k++) { v = S[(oy + int(TO[k] / 4096)) * W + ox + TO[k] % 4096]; s += v; ss += v * v; st += v * TV[k] }
  vs = ss - s * s / n
  if (vs <= 0) return 0
  return (st - tm * s) / sqrt(vs * tn)
}
function tmpl(P, W, x0, y0, tw, th, TO, TV,    x, y, n, s, k) {
  n = 0; s = 0
  for (y = 0; y < th; y++) for (x = 0; x < tw; x++) { TO[n] = y * 4096 + x; TV[n] = P[(y0 + y) * W + x0 + x]; s += TV[n]; n++ }
  TM = s / n; TN = 0; for (k = 0; k < n; k++) TN += (TV[k] - TM) ^ 2
  return n
}
{ r = NR - 1; if (r < AH) for (x = 0; x < AW; x++) T[r * AW + x] = $(x + 1) + 0; else for (x = 0; x < AW; x++) S[(r - AH) * AW + x] = $(x + 1) + 0 }
END {
  x0 = X0 - 2; y0 = Y0 - 2; x1 = X1 + 2; y1 = Y1 + 2
  if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0; if (x1 > AW - 1) x1 = AW - 1; if (y1 > AH - 1) y1 = AH - 1
  tw = x1 - x0 + 1; th = y1 - y0 + 1
  F = int((tw < th ? tw : th) / 7); if (F > 4) F = 4; if (F < 1) F = 1
  # ---- coarse search on shrunk pictures
  # the searched picture gets an empty border: the box may stick out a little when the logo sits close to the edge of the video
  G = int(tw / 6) + 1; SW = AW + 2 * G; SH = AH + 2 * G
  for (i = 0; i < SW * SH; i++) Z[i] = 0
  for (y = 0; y < AH; y++) for (x = 0; x < AW; x++) Z[(y + G) * SW + x + G] = S[y * AW + x]
  tdw = int(AW / F); down(T, AW, TD, tdw, int(AH / F), F)
  w = int(SW / F); h = int(SH / F); down(Z, SW, SD, w, h, F)
  cw = int(tw / F); ch = int(th / F); n = tmpl(TD, tdw, int(x0 / F), int(y0 / F), cw, ch, TO, TV)
  if (TN <= 0) { print "0 0 0"; exit }
  K = 0
  for (y = 0; y + ch <= h; y++) for (x = 0; x + cw <= w; x++) {
    c = ncc(SD, w, x, y, n, TO, TV, TM, TN)
    if (K >= 8 && c <= BC[7]) continue
    # keep the 8 best places that are not on top of each other
    hit = -1; for (k = 0; k < K; k++) if ((BX[k] - x) ^ 2 < (cw / 2) ^ 2 && (BY[k] - y) ^ 2 < (ch / 2) ^ 2) { hit = k; break }
    if (hit >= 0) { if (c <= BC[hit]) continue; k = hit } else { k = (K < 8 ? K++ : 7) }
    while (k > 0 && BC[k - 1] < c) { BC[k] = BC[k - 1]; BX[k] = BX[k - 1]; BY[k] = BY[k - 1]; k-- }
    BC[k] = c; BX[k] = x; BY[k] = y
  }
  # ---- fine search around the best coarse places
  n = tmpl(T, AW, x0, y0, tw, th, UO, UV); um = TM; un = TN; best = -2
  for (k = 0; k < K; k++) for (dy = -F; dy <= F; dy++) for (dx = -F; dx <= F; dx++) {
    x = BX[k] * F + dx; y = BY[k] * F + dy; if (x < 0 || y < 0 || x + tw > SW || y + th > SH) continue
    c = ncc(Z, SW, x, y, n, UO, UV, um, un)
    if (c > best) { best = c; bx = x; by = y }
  }
  printf "%d %d %.3f\n", bx - G + (X0 - x0), by - G + (Y0 - y0), best
}
MATCH_AWK
}
TPL_E=(); TPL_B=(); TPL_M=()
logo_template() {   # $1 src $2 logo index [$3 times to look at, default: the logo's own] : a clean outline of that logo and a tight box -> TPL_*
  local src=$1 i=$2 spec=${3-${LG_T[$2]}} x0 y0 x1 y1 aw ah k mx=0 ux0=999999 uy0=999999 ux1=-1 uy1=-1 cx cy
  local -a hit=()
  read -r x0 y0 x1 y1 aw ah <<<"${LG_AB[i]}"
  [[ -n $ah ]] || return 1
  # the pieces are chosen by the logo's box as it is NOW (it may have been tightened since the first scan)
  x0=$(( LG_BX[i] * aw / LG_FW )); y0=$(( LG_BY[i] * ah / LG_FH )); x1=$(( (LG_BX[i] + LG_BW[i]) * aw / LG_FW )); y1=$(( (LG_BY[i] + LG_BH[i]) * ah / LG_FH ))
  TPL_E[i]=${LG_EF[i]}; TPL_B[i]=${LG_AB[i]}; TPL_M[i]=${LG_SRC[i]}
  logo_adims
  (( AW == aw && AH == ah )) || return 0
  logo_sample_at "$src" "$LGD/t.raw" "$AW" "$AH" "" < <(logo_times 21 "$spec")
  (( LG_GOT >= 9 )) || return 0
  logo_odd "$LGD/t.raw" "$AW" "$AH"
  logo_detect_core "t$i" "$LGD" "$LGD/t.raw" "$LG_GOT" "$AW" "$AH" 1 8
  rm -f -- "$LGD/t.raw"
  [[ -s $LGD/t$i.e ]] || return 0
  TPL_E[i]=$LGD/t$i.e
  for (( k = 0; k < DT_N; k++ )); do        # the pieces whose middle lies inside the logo's box
    cx=$(( (DT_X0[k] + DT_X1[k]) / 2 )); cy=$(( (DT_Y0[k] + DT_Y1[k]) / 2 ))
    (( cx >= x0 - 4 && cx <= x1 + 4 && cy >= y0 - 4 && cy <= y1 + 4 )) || continue
    hit+=("$k"); (( DT_C[k] > mx )) && mx=${DT_C[k]}
  done
  for k in "${hit[@]}"; do
    (( DT_C[k] * 100 >= mx * 15 )) || continue
    (( DT_X0[k] < ux0 )) && ux0=${DT_X0[k]}; (( DT_Y0[k] < uy0 )) && uy0=${DT_Y0[k]}
    (( DT_X1[k] > ux1 )) && ux1=${DT_X1[k]}; (( DT_Y1[k] > uy1 )) && uy1=${DT_Y1[k]}
  done
  (( ux1 > ux0 && uy1 > uy0 )) || return 0
  TPL_B[i]="$ux0 $uy0 $ux1 $uy1 $aw $ah"
  [[ -s $LGD/t$i.pgm ]] && TPL_M[i]=$LGD/t$i.pgm
  return 0
}
logo_match() {   # $1 logo index (the template)  $2 edge picture to search -> "x y score" (analysis coordinates of the box's top-left)
  local x0 y0 x1 y1 aw ah
  read -r x0 y0 x1 y1 aw ah <<<"${TPL_B[$1]}"
  [[ -s ${TPL_E[$1]} && -s $2 && -n $ah ]] || return 1
  [[ -s $LGD/match.awk ]] || logo_match_awk > "$LGD/match.awk"
  { od -An -v -tu1 -w"$aw" "${TPL_E[$1]}"; od -An -v -tu1 -w"$aw" "$2"; } | awk -v AW="$aw" -v AH="$ah" -v X0="$x0" -v Y0="$y0" -v X1="$x1" -v Y1="$y1" -f "$LGD/match.awk"
}
logo_edges_of() {   # $1 src $2 tag $3 start $4 end -> $LGD/$2.e = edge picture of the median of that stretch
  logo_adims
  logo_sample_at "$1" "$LGD/$2.raw" "$AW" "$AH" "" < <(logo_times 11 "$3-$4")
  (( LG_GOT >= 5 )) || return 1
  logo_odd "$LGD/$2.raw" "$AW" "$AH"
  logo_detect_core "$2" "$LGD" "$LGD/$2.raw" "$LG_GOT" "$AW" "$AH" 1 4
  rm -f -- "$LGD/$2.raw" "$LGD/$2.pgm"
  [[ -s $LGD/$2.e ]]
}
logo_spec_join() {   # "a-b,c-d,..." -> sorted, touching spans joined
  awk -v s="$1" 'BEGIN{ n = split(s, e, ",")
    for (i = 1; i <= n; i++) { split(e[i], p, "-"); S[i] = p[1] + 0; T[i] = p[2] + 0 }
    for (i = 2; i <= n; i++) { a = S[i]; b = T[i]; for (j = i - 1; j >= 1 && S[j] > a; j--) { S[j + 1] = S[j]; T[j + 1] = T[j] } S[j + 1] = a; T[j + 1] = b }
    o = 0; for (i = 1; i <= n; i++) { if (o && S[i] <= T[o] + 0.5) { if (T[i] > T[o]) T[o] = T[i] } else { o++; S[o] = S[i]; T[o] = T[i] } }
    for (i = 1; i <= o; i++) printf "%s%.2f-%.2f", (i > 1 ? "," : ""), S[i], T[i] }'
}
logo_gaps() {   # stretches of the range in which none of the timed logos is on -> lines "start end"
  local i all=""
  for (( i = 0; i < LG_N; i++ )); do [[ -n ${LG_T[i]} ]] && all+="${all:+,}${LG_T[i]}"; done
  [[ -n $all ]] || return 0
  awk -v s="$(logo_spec_join "$all")" -v a="$LG_FROM" -v b="$LG_TO" 'BEGIN{ n = split(s, e, ","); c = a
    for (i = 1; i <= n; i++) { split(e[i], p, "-"); if (p[1] - c > 0.4) printf "%.3f %.3f\n", c, p[1]; if (p[2] + 0 > c) c = p[2] + 0 }
    if (b - c > 0.4) printf "%.3f %.3f\n", c, b }'
}
logo_shift_mask() {   # $1 mask (P2) $2 dx $3 dy (analysis pixels) $4 out $5 "x0 y0 x1 y1" (what belongs to the logo)
  local bx0 by0 bx1 by1
  read -r bx0 by0 bx1 by1 <<<"$5"
  awk -v dx="$2" -v dy="$3" -v X0="$(( bx0 - 2 ))" -v Y0="$(( by0 - 2 ))" -v X1="$(( bx1 + 2 ))" -v Y1="$(( by1 + 2 ))" 'NR == 1 { print; next } NR == 2 { w = $1; h = $2; print; next } NR == 3 { print; next }
    { for (i = 1; i <= NF; i++) v[n++] = $i }
    END { for (y = 0; y < h; y++) { l = ""; for (x = 0; x < w; x++) { sx = x - dx; sy = y - dy; l = l ((sx >= 0 && sy >= 0 && sx < w && sy < h && sx >= X0 && sx <= X1 && sy >= Y0 && sy <= Y1) ? v[sy * w + sx] : 0) " " } print l } }' "$1" > "$4"
  [[ -s $4 ]]
}
logo_snap() {   # $1 src $2 logo index : the match was only partial (mirrored / different layout) - take EVERY piece of outline next to it
  local LG_PCT=0.70      # a small cut-out is mostly logo: the noise level is read lower in the ranking
  local src=$1 i=$2 fw=$LG_FW fh=$LG_FH ex ey rx ry x2 y2 rw rh AW AH sv=$LOGO_SENS bx0 by0 bx1 by1 ux0 uy0 ux1 uy1 k n=1 g mw mh nx0 ny0 nx1 ny1
  local -a used=()
  ex=$(( LG_BW[i] * 6 / 10 )); ey=$(( LG_BH[i] * 8 / 10 )); (( ex < 32 )) && ex=32; (( ey < 24 )) && ey=24
  rx=$(( LG_BX[i] - ex )); ry=$(( LG_BY[i] - ey )); x2=$(( LG_BX[i] + LG_BW[i] + ex )); y2=$(( LG_BY[i] + LG_BH[i] + ey ))
  (( rx < 0 )) && rx=0; (( ry < 0 )) && ry=0; (( x2 > fw )) && x2=$fw; (( y2 > fh )) && y2=$fh
  rx=$(( rx / 2 * 2 )); ry=$(( ry / 2 * 2 )); rw=$(( (x2 - rx) / 2 * 2 )); rh=$(( (y2 - ry) / 2 * 2 ))
  (( rw >= 32 && rh >= 32 )) || return 1
  AW=$rw; (( AW > 480 )) && AW=480; AH=$(( (rh * AW + rw / 2) / rw )); (( AW % 2 )) && AW=$(( AW - 1 )); (( AH % 2 )) && AH=$(( AH + 1 ))
  logo_sample_at "$src" "$LGD/sn.raw" "$AW" "$AH" "crop=$rw:$rh:$rx:$ry," < <(logo_times 21 "${LG_T[i]}")
  (( LG_GOT >= 9 )) || return 1
  logo_odd "$LGD/sn.raw" "$AW" "$AH"
  LOGO_SENS=high; logo_detect_core "sn$i" "$LGD" "$LGD/sn.raw" "$LG_GOT" "$AW" "$AH" 0 12; k=$?; LOGO_SENS=$sv
  rm -f -- "$LGD/sn.raw"
  (( k == 0 )) || return 1
  # the matched box, in the coordinates of this cut-out
  bx0=$(( (LG_BX[i] - rx) * AW / rw )); by0=$(( (LG_BY[i] - ry) * AH / rh )); bx1=$(( (LG_BX[i] + LG_BW[i] - rx) * AW / rw )); by1=$(( (LG_BY[i] + LG_BH[i] - ry) * AH / rh ))
  ux0=$bx0; uy0=$by0; ux1=$bx1; uy1=$by1
  mw=$(( (bx1 - bx0) * 17 / 10 )); mh=$(( (by1 - by0) * 15 / 10 )); g=$(( (by1 - by0) / 4 )); (( g < 4 )) && g=4
  while (( n )); do       # add every piece that touches (or nearly touches) what we have, as long as it stays logo-sized
    n=0
    for (( k = 0; k < DT_N; k++ )); do
      [[ -z ${used[k]-} ]] || continue
      (( DT_X0[k] <= ux1 + g && DT_X1[k] >= ux0 - g && DT_Y0[k] <= uy1 + g && DT_Y1[k] >= uy0 - g )) || continue
      nx0=$(( DT_X0[k] < ux0 ? DT_X0[k] : ux0 )); ny0=$(( DT_Y0[k] < uy0 ? DT_Y0[k] : uy0 ))
      nx1=$(( DT_X1[k] > ux1 ? DT_X1[k] : ux1 )); ny1=$(( DT_Y1[k] > uy1 ? DT_Y1[k] : uy1 ))
      (( nx1 - nx0 <= mw && ny1 - ny0 <= mh )) || continue
      ux0=$nx0; uy0=$ny0; ux1=$nx1; uy1=$ny1; used[k]=1; n=1
    done
  done
  logo_map "$ux0" "$uy0" "$ux1" "$uy1" "$AW" "$AH" "$rx" "$ry" "$rw" "$rh"
  local newm="$LGD/snm$i.png"
  ffmpeg -nostdin -v error -y -i "$LGD/sn$i.pgm" \
    -vf "dilation,scale=${rw}:${rh}:flags=bilinear,lut=y='if(gt(val\\,64)\\,255\\,0)',format=gray,pad=${fw}:${fh}:${rx}:${ry}:black" -frames:v 1 "$newm" 2>>"$LOG"
  [[ -s $newm ]] || return 1
  LG_BX[i]=$MP_X; LG_BY[i]=$MP_Y; LG_BW[i]=$MP_W; LG_BH[i]=$MP_H; LG_SRC[i]=$newm; LG_MODE[i]=shape; logo_clamp "$i"
  local aw ah rest
  read -r rest rest rest rest aw ah <<<"${LG_AB[i]}"
  LG_AB[i]="$(( LG_BX[i] * aw / fw )) $(( LG_BY[i] * ah / fh )) $(( (LG_BX[i] + LG_BW[i]) * aw / fw - 1 )) $(( (LG_BY[i] + LG_BH[i]) * ah / fh - 1 )) $aw $ah"
  LG_NOREF+=" $i "       # already measured finely: the later sharpening must not shrink it again
  return 0
}
logo_gap_add() {   # $1 src $2 template $3 x $4 y $5 from $6 to $7 edge picture $8 time before ("" = none) $9 time after ("" = none)
  local src=$1 t=$2 x=$3 y=$4 lo=$5 hi=$6 score=${10:-1} x0 y0 x1 y1 aw ah dx dy idx mid
  read -r x0 y0 x1 y1 aw ah <<<"${TPL_B[t]}"
  dx=$(( x - x0 )); dy=$(( y - y0 ))
  if (( dx >= -4 && dx <= 4 && dy >= -4 && dy <= 4 )); then      # the same place: that logo was simply on for longer
    [[ -n ${LG_T[t]} ]] && LG_T[t]=$(logo_spec_join "${LG_T[t]},$lo-$hi")
    ok "  Logo $(( t + 1 )) is also there at $lo-$hi s."
    return 0
  fi
  logo_shift_mask "${TPL_M[t]}" "$dx" "$dy" "$LGD/gm$LG_N.pgm" "$x0 $y0 $x1 $y1" || return 1
  local nx0=$(( x0 + dx )) ny0=$(( y0 + dy )) nx1=$(( x1 + dx )) ny1=$(( y1 + dy ))
  (( nx0 < 0 )) && nx0=0; (( ny0 < 0 )) && ny0=0; (( nx1 > aw - 1 )) && nx1=$(( aw - 1 )); (( ny1 > ah - 1 )) && ny1=$(( ah - 1 ))
  logo_map "$nx0" "$ny0" "$nx1" "$ny1" "$aw" "$ah" 0 0 "$LG_FW" "$LG_FH"
  logo_add "$MP_X" "$MP_Y" "$MP_W" "$MP_H" shape "$LGD/gm$LG_N.pgm" "" "$7" "$nx0 $ny0 $nx1 $ny1 $aw $ah"
  idx=$(( LG_N - 1 )); logo_clamp "$idx"
  # ask the pictures themselves where it really starts and ends
  mid=$(awk -v a="$lo" -v b="$hi" 'BEGIN{ printf "%.3f", (a + b) / 2 }')
  if [[ -n $8 ]] && logo_track start "$idx" "$mid" "$8" "$LG_FROM"; then lo=$(awk -v a="$lo" -v e="$LG_EDGE" 'BEGIN{ printf "%.3f", (e < a ? e : a) }'); fi
  if [[ -n $9 ]] && logo_track end "$idx" "$mid" "$9" "$LG_TO"; then hi=$(awk -v a="$hi" -v e="$LG_EDGE" 'BEGIN{ printf "%.3f", (e > a ? e : a) }'); fi
  LG_T[idx]=$(awk -v s="$lo" -v t="$hi" -v a="$LG_FROM" -v b="$LG_TO" 'BEGIN{ s -= 0.12; t += 0.12; if (s < a) s = a; if (t > b) t = b; printf "%.2f-%.2f", s, t }')
  awk -v v="$score" 'BEGIN{ exit !(v < 0.75) }' && logo_snap "$src" "$idx"
  ok "  The same logo was also found $(logo_where "$idx") at ${LG_T[idx]} s."
}
logo_search_stretch() {   # $1 src $2 g0 $3 g1 $4 piece length $5 stop-at-first-miss (1|0) $6.. template indexes
  local src=$1 g0=$2 g1=$3 len=$4 stop=$5 n k j i x y sc best bt bx by x0 y0 rest same c0 c1 tag
  shift 5
  local -a HT=() HX=() HY=() HS=() PS=() PE=() PF=()
  n=$(awk -v a="$g0" -v b="$g1" -v l="$len" 'BEGIN{ n = int((b - a) / l + 0.999); if (n < 1) n = 1; if (n > 40) n = 40; print n }')
  for (( k = 0; k < n; k++ )); do
    c0=$(awk -v a="$g0" -v b="$g1" -v n="$n" -v k="$k" 'BEGIN{ printf "%.3f", a + (b - a) * k / n }')
    c1=$(awk -v a="$g0" -v b="$g1" -v n="$n" -v k="$k" 'BEGIN{ printf "%.3f", a + (b - a) * (k + 1) / n }')
    PS[k]=$c0; PE[k]=$c1; HT[k]=-1
    LG_GAPS=$(( LG_GAPS + 1 )); tag=g$LG_GAPS; PF[k]=$LGD/$tag.e
    logo_edges_of "$src" "$tag" "$c0" "$c1" || { (( stop )) && break; continue; }
    best=-2; bt=-1
    for i in "$@"; do
      read -r x y sc < <(logo_match "$i" "${PF[k]}") || continue
      if awk -v a="$sc" -v b="$best" 'BEGIN{ exit !(a > b) }'; then best=$sc; bt=$i; bx=$x; by=$y; fi
    done
    (( LOGO_DEBUG )) && printf '\n[debug] gap %s-%ss: best %s at %s,%s (logo %s)' "$c0" "$c1" "$best" "$bx" "$by" "$(( bt + 1 ))" >&2
    (( bt >= 0 )) || { (( stop )) && break; continue; }
    read -r x0 y0 rest <<<"${TPL_B[bt]}"
    same=0; (( bx - x0 >= -4 && bx - x0 <= 4 && by - y0 >= -4 && by - y0 <= 4 )) && same=1
    if (( stop )); then      # fixed mode: ONE clear other place from the start on, or nothing
      (( ! same )) && awk -v v="$best" 'BEGIN{ exit !(v >= 0.65) }' || break
      (( k == 0 )) || (( bx - HX[0] >= -4 && bx - HX[0] <= 4 && by - HY[0] >= -4 && by - HY[0] <= 4 )) || break
      HT[k]=$bt; HX[k]=$bx; HY[k]=$by; HS[k]=$best
    # moving mode: a clear match anywhere; a weaker one only exactly where that logo already sits
    elif awk -v v="$best" -v s="$same" 'BEGIN{ exit !(v >= 0.5 || (s && v >= 0.35)) }'; then HT[k]=$bt; HX[k]=$bx; HY[k]=$by; HS[k]=$best; fi
  done
  k=0
  while (( k < n )); do
    if (( ${HT[k]:--1} < 0 )); then k=$(( k + 1 )); continue; fi
    j=$k
    while (( j + 1 < n )) && (( ${HT[j+1]:--1} >= 0 )) && (( HX[j+1] - HX[k] >= -4 && HX[j+1] - HX[k] <= 4 && HY[j+1] - HY[k] >= -4 && HY[j+1] - HY[k] <= 4 )); do j=$(( j + 1 )); done
    local before="" after=""     # a moment just outside the matched pieces: the edge lies between
    before=$(awk -v s="${PS[k]}" -v a="$LG_FROM" -v l="$len" 'BEGIN{ if (s > a + 0.05) { x = s - (l < 1 ? l : 1); if (x < a) x = a; printf "%.3f", x } }')
    after=$(awk -v s="${PE[j]}" -v b="$LG_TO" -v l="$len" 'BEGIN{ if (s < b - 0.05) { x = s + (l < 1 ? l : 1); if (x > b) x = b; printf "%.3f", x } }')
    logo_gap_add "$src" "${HT[k]}" "${HX[k]}" "${HY[k]}" "${PS[k]}" "${PE[j]}" "${PF[k]}" "$before" "$after" "${HS[k]}"
    k=$(( j + 1 ))
  done
}
logo_fill_gaps() {   # $1 src $2 piece length : moving mode - search every stretch in which no logo is on
  local src=$1 len=$2 i nt=$LG_N g0 g1 line
  local -a tpl=() gaps=()
  for (( i = 0; i < nt; i++ )); do tpl+=("$i"); done
  (( nt > 0 )) || return 0
  mapfile -t gaps < <(logo_gaps)
  (( ${#gaps[@]} )) || return 0
  for (( i = 0; i < nt; i++ )); do logo_template "$src" "$i"; done
  for line in "${gaps[@]}"; do
    read -r g0 g1 <<<"$line"
    info "  No logo between $g0 and $g1 s so far - looking there for the same logo ..."
    logo_search_stretch "$src" "$g0" "$g1" "$len" 0 "${tpl[@]}"
  done
}
logo_check_start() {   # $1 src : fixed mode - a logo that is not at its place in the first picture may start somewhere else
  local src=$1 i nt=$LG_N a=$LG_FROM end v
  awk -v a="$a" -v b="$LG_TO" 'BEGIN{ exit !(b - a >= 6) }' || return 0
  end=$(awk -v a="$a" -v b="$LG_TO" 'BEGIN{ x = a + 24; if (x > b) x = b; printf "%.3f", x }')
  for (( i = 0; i < nt; i++ )); do
    logo_present "$i" "$a" && continue
    v=$LG_NCC
    # only for a logo that really stays put later on (a flickering piece of the scenery must not be chased around)
    local k seen=0 vals=""
    for (( k = 0; k < 6; k++ )); do
      logo_present "$i" "$(awk -v a="$a" -v b="$LG_TO" -v k="$k" 'BEGIN{ printf "%.3f", a + (b - a) * (0.4 + 0.11 * k) }')" && seen=$(( seen + 1 )); vals+=" $LG_NCC"
    done
    (( LOGO_DEBUG )) && printf '\n[debug] start check logo %d: at start %s, later%s' "$(( i + 1 ))" "$v" "$vals" >&2
    (( seen >= 5 )) || continue
    info "  Logo $(( i + 1 )) is not at its place in the first picture - looking for it elsewhere ..."
    logo_template "$src" "$i" "$(awk -v a="$a" -v b="$LG_TO" 'BEGIN{ printf "%.2f-%.2f", a + (b - a) * 0.4, b }')"
    logo_search_stretch "$src" "$a" "$end" 3 1 "$i"
  done
}

# ------------------------------------------------------------ moving logos
logo_present() {   # $1 index $2 time -> 0 when logo $1 is on the picture around that time (edge-pattern correlation inside its box)
  LG_NCC=0
  logo_ncc_scan "$1" "$2" "$(awk -v t="$2" 'BEGIN{ printf "%.3f", t + 0.4 }')" 8 || return 1
  LG_NCC=$(awk 'BEGIN{ m = -1 } $2 + 0 > m { m = $2 + 0 } END { print m }' <<<"$LG_PS")
  awk -v v="${LG_NCC:-0}" -v th="$LOGO_NCC" 'BEGIN{ exit !(v >= th) }'
}
LOGO_NCC=0.35; LG_NCC=0; LG_SRCVID=""; LG_GAPS=0; LG_NOREF=""
logo_ncc_scan() {   # $1 index $2 t0 $3 t1 $4 fps -> LG_PS = lines "f ncc" (frame f is at t0 + f/fps): how well the edge pattern of logo $1 matches the picture
                    # inside its box, for every sampled frame between t0 and t1, in ONE ffmpeg run. rc 0 ok.
  local i=$1 t0=$2 t1=$3 fps=$4 x0 y0 x1 y1 aw ah d
  read -r x0 y0 x1 y1 aw ah <<<"${LG_AB[i]}"
  LG_PS=""
  [[ -n ${LG_EF[i]} && -s ${LG_EF[i]} && -n $aw && -n $LG_SRCVID ]] || return 1
  awk -v a="$t0" 'BEGIN{ exit !(a < 0) }' && t0=0
  d=$(awk -v a="$t0" -v b="$t1" 'BEGIN{ d = b - a; if (d < 0.12) d = 0.12; printf "%.3f", d }')
  rm -f -- "$LGD/ps.raw"
  ffmpeg -nostdin -v error -y -ss "$t0" -t "$d" -i "$LG_SRCVID" -an -sn -dn \
    -vf "fps=$fps,scale=${aw}:${ah}:flags=area,format=gray,sobel" -f rawvideo -pix_fmt gray "$LGD/ps.raw" 2>>"$LOG" || return 1
  [[ $(fsize "$LGD/ps.raw") -ge $(( aw * ah )) ]] || return 1
  LG_PS=$( { od -An -v -tu1 -w"$aw" "${LG_EF[i]}"; od -An -v -tu1 -w"$aw" "$LGD/ps.raw"; } | awk -v AW="$aw" -v AH="$ah" \
    -v X0="$(( x0 - 1 ))" -v Y0="$(( y0 - 1 ))" -v X1="$(( x1 + 1 ))" -v Y1="$(( y1 + 1 ))" '
    BEGIN { if (X0 < 0) X0 = 0; if (Y0 < 0) Y0 = 0; if (X1 > AW - 1) X1 = AW - 1; if (Y1 > AH - 1) Y1 = AH - 1; n = 0; sa = 0; saa = 0; F = -1 }
    { r = NR - 1
      if (r < AH) {
        if (r >= Y0 && r <= Y1) for (x = X0; x <= X1; x++) { v = $(x + 1) + 0; A[r, x] = v; n++; sa += v; saa += v * v }
        next }
      r -= AH; f = int(r / AH); y = r - f * AH
      if (f > F) F = f
      if (y < Y0 || y > Y1) next
      for (x = X0; x <= X1; x++) { b = $(x + 1) + 0; SB[f] += b; SBB[f] += b * b; SAB[f] += A[y, x] * b }
    }
    END { if (n < 4) exit
      va = saa - sa * sa / n
      for (f = 0; f <= F; f++) {
        vb = SBB[f] - SB[f] * SB[f] / n; cv = SAB[f] - sa * SB[f] / n
        if (va <= 0 || vb <= 0) c = 0; else c = cv / sqrt(va * vb)
        printf "%d %.3f\n", f, c } }')
  rm -f -- "$LGD/ps.raw"
  [[ -n $LG_PS ]]
}
logo_cut() {   # $1 = L (logo is there on the left, gone on the right) | R ; $2 threshold ; "f ncc" lines on stdin -> "cut nframes presentframes"
               # the cut that agrees best with the per-frame verdicts (one clean switch); ties keep the logo longer
  awk -v DIR="$1" -v TH="$2" '{ f = $1 + 0; v[f] = ($2 + 0 >= TH) ? 1 : 0; nf = f + 1; np += v[f] }
    END { best = -1; bc = 0
      for (c = 0; c <= nf; c++) {
        s = 0
        for (f = 0; f < nf; f++) { if (DIR == "L") s += (f < c) ? v[f] : 1 - v[f]; else s += (f >= c) ? v[f] : 1 - v[f] }
        if (s > best || (s == best && DIR == "L")) { best = s; bc = c }
      }
      print bc, nf, np }'
}
logo_edge_find() {   # $1 index $2 a time where the logo IS there $3 a time where it is NOT -> LG_EDGE = the second it switches (about 0.08 s accurate)
                     # rc 0 = the logo was really seen at the "there" end (LG_EDGE_FAR=1: it is still there at the far end too), rc 1 = could not be confirmed
  local i=$1 tp=$2 ta=$3 t0 t1 dir fps dur cut nf np step vanch th
  LG_EDGE_FAR=0
  if awk -v p="$tp" -v q="$ta" 'BEGIN{ exit !(p <= q) }'; then t0=$tp; t1=$ta; dir=L; else t0=$ta; t1=$tp; dir=R; fi
  dur=$(awk -v a="$t0" -v b="$t1" 'BEGIN{ printf "%.3f", b - a }')
  LG_EDGE=$tp
  awk -v d="$dur" 'BEGIN{ exit !(d < 0.05) }' && return 1
  fps=$(awk -v d="$dur" -v f="$LOGO_EDGEFPS" 'BEGIN{ if (d * f > 48) f = 48 / d; if (f < 1) f = 1; printf "%.3f", f }')
  logo_ncc_scan "$i" "$t0" "$t1" "$fps" || return 1
  (( LOGO_DEBUG > 1 )) && printf '\n[ncc] logo %s scan %s..%s fps %s dir %s: %s' "$i" "$t0" "$t1" "$fps" "$dir" "$(tr '\n' ' ' <<<"$LG_PS")" >&2
  # how well does the logo match at the end where it must be? (busy scenes match less well, so the bar follows that level)
  vanch=$(awk -v DIR="$dir" '{ v[NR - 1] = $2 + 0 } END { n = NR; if (n < 1) { print 0; exit } k = (n < 3 ? n : 3); s = 0
    for (j = 0; j < k; j++) s += (DIR == "L") ? v[j] : v[n - 1 - j]; printf "%.3f", s / k }' <<<"$LG_PS")
  awk -v v="$vanch" 'BEGIN{ exit !(v >= 0.22) }' || return 1
  th=$(awk -v v="$vanch" -v t="$LOGO_NCC" 'BEGIN{ x = 0.55 * v; if (x > t) x = t; printf "%.3f", x }')
  read -r cut nf np < <(logo_cut "$dir" "$th" <<<"$LG_PS")
  (( np > 0 )) || return 1
  if [[ $dir == L ]]; then (( cut >= nf )) && LG_EDGE_FAR=1; else (( cut <= 0 )) && LG_EDGE_FAR=1; fi
  LG_EDGE=$(awk -v t="$t0" -v c="$cut" -v f="$fps" -v b="$t1" 'BEGIN{ e = t + (c - 0.5) / f; if (e < t) e = t; if (e > b) e = b; printf "%.3f", e }')
  step=$(awk -v f="$fps" 'BEGIN{ printf "%.3f", 1 / f }')
  if (( ! LG_EDGE_FAR )) && awk -v s="$step" 'BEGIN{ exit !(s > 0.13) }'; then   # coarse scan: look again, finely, around the switch
    local e0 e1
    e0=$(awk -v e="$LG_EDGE" -v s="$step" -v a="$t0" 'BEGIN{ x = e - s; if (x < a) x = a; printf "%.3f", x }')
    e1=$(awk -v e="$LG_EDGE" -v s="$step" -v b="$t1" 'BEGIN{ x = e + s; if (x > b) x = b; printf "%.3f", x }')
    if logo_ncc_scan "$i" "$e0" "$e1" 24; then
      read -r cut nf np < <(logo_cut "$dir" "$th" <<<"$LG_PS")
      (( np > 0 )) && LG_EDGE=$(awk -v t="$e0" -v c="$cut" -v b="$e1" 'BEGIN{ e = t + (c - 0.5) / 24; if (e < t) e = t; if (e > b) e = b; printf "%.3f", e }')
    fi
  fi
  return 0
}
logo_track() {   # $1 end|start $2 index $3 a time where the logo surely is $4 where the windows say it is gone (the bracket) $5 limit (the end / start of the range)
                 # -> LG_EDGE. Looks at the bracket; if the logo is STILL there at its far end (a scene in which the window scan could see nothing,
                 # e.g. a still picture) it keeps looking on, 3 s at a time, until the logo is gone or the range ends. rc 1 = not confirmed at all.
  local d=$1 i=$2 tp=$3 ta=$4 lim=$5 n=0 last="" nta
  while (( n < 80 )); do
    n=$(( n + 1 ))
    if ! logo_edge_find "$i" "$tp" "$ta"; then [[ -n $last ]] && break; return 1; fi
    last=$LG_EDGE
    (( LG_EDGE_FAR )) || break
    awk -v t="$ta" -v l="$lim" 'BEGIN{ x = t - l; if (x < 0) x = -x; exit !(x < 0.08) }' && break      # reached the limit
    tp=$ta
    if [[ $d == end ]]; then nta=$(awk -v t="$ta" -v l="$lim" 'BEGIN{ x = t + 3; if (x > l) x = l; printf "%.3f", x }')
    else nta=$(awk -v t="$ta" -v l="$lim" 'BEGIN{ x = t - 3; if (x < l) x = l; printf "%.3f", x }'); fi
    ta=$nta
  done
  LG_EDGE=$last
  return 0
}
logo_bisect() {   # old helper kept for the self-test list: $1 index $2 time where it IS there $3 time where it is NOT -> LG_EDGE
  logo_edge_find "$1" "$2" "$3"; return 0
}
logo_boxes_alike() {   # box1 x y w h  box2 x y w h -> 0 when they are the same logo place
  local ix iy inter un
  ix=$(( ( $1 + $3 < $5 + $7 ? $1 + $3 : $5 + $7 ) - ( $1 > $5 ? $1 : $5 ) )); iy=$(( ( $2 + $4 < $6 + $8 ? $2 + $4 : $6 + $8 ) - ( $2 > $6 ? $2 : $6 ) ))
  (( ix > 0 && iy > 0 )) || return 1
  inter=$(( ix * iy )); un=$(( $3 * $4 + $7 * $8 - inter ))
  (( inter * 100 >= un * 40 ))
}
logo_pattern_ncc() {   # $1 edge file 1  $2 "x0 y0 x1 y1 aw ah"  $3 edge file 2  $4 box 2 -> how alike the two outlines are (-1 .. 1), small shifts allowed
  local ax0 ay0 ax1 ay1 aw ah bx0 by0 bx1 by1 bw bh
  read -r ax0 ay0 ax1 ay1 aw ah <<<"$2"; read -r bx0 by0 bx1 by1 bw bh <<<"$4"
  [[ -s $1 && -s $3 && $aw == "$bw" && $ah == "$bh" ]] || { echo -1; return 0; }
  { od -An -v -tu1 -w"$aw" "$1"; od -An -v -tu1 -w"$aw" "$3"; } | awk -v AW="$aw" -v AH="$ah" -v AX="$ax0" -v AY="$ay0" -v BX="$bx0" -v BY="$by0" \
    -v CW="$(( (ax1 - ax0 < bx1 - bx0 ? ax1 - ax0 : bx1 - bx0) + 1 ))" -v CH="$(( (ay1 - ay0 < by1 - by0 ? ay1 - ay0 : by1 - by0) + 1 ))" '
    { r = NR - 1
      if (r < AH) { if (r >= AY - 3 && r <= AY + CH + 3) for (x = 0; x < AW; x++) P[r, x] = $(x + 1) + 0; next }
      y = r - AH; if (y >= BY - 3 && y <= BY + CH + 3) for (x = 0; x < AW; x++) Q[y, x] = $(x + 1) + 0 }
    END { best = -1
      for (dy = -2; dy <= 2; dy++) for (dx = -2; dx <= 2; dx++) {
        n = 0; sa = 0; sb = 0; saa = 0; sbb = 0; sab = 0
        for (y = 0; y < CH; y++) for (x = 0; x < CW; x++) {
          px = AX + x; py = AY + y; qx = BX + x + dx; qy = BY + y + dy
          if (px < 0 || px >= AW || py < 0 || py >= AH || qx < 0 || qx >= AW || qy < 0 || qy >= AH) continue
          a = P[py, px] + 0; b = Q[qy, qx] + 0; n++; sa += a; sb += b; saa += a * a; sbb += b * b; sab += a * b }
        if (n < 8) continue
        va = saa - sa * sa / n; vb = sbb - sb * sb / n
        if (va <= 0 || vb <= 0) continue
        c = (sab - sa * sb / n) / sqrt(va * vb); if (c > best) best = c }
      printf "%.3f", best }'
}
logo_detect_moving() { spin_start "logo scan"; logo_detect_moving_run "$@"; local rc=$?; spin_stop; return $rc; }
logo_detect_moving_run() {   # $1 src $2 wd -> instances (one per place, with time spans) ; rc 0 found, 1 none, 2 error
  # v3.5.3: windows overlap (default 50 %) and sit close together, the first window starts AT the first frame and a short
  # head / tail window watches the first and last seconds; every switch time is found with a 12-fps presence scan
  # (about 0.08 s accurate) instead of a few single-frame questions; a place seen only once is accepted when it looks like a logo already found.
  local src=$1 wd=$2 AW AH range Lw Lh K stride nw nwin k fb got i j rc a b minw nsk=0 nst=0 nrm kb fpsv
  local -a WS=() WL=() WK=() WU=() CX=() CY=() CW=() CH=() CC=() CBEST=() CWIN=() CIND=() CACC=() CRUNS=() CCOV=()
  local -a PX=() PY=() PW=() PH=() PC=() PK=() PA=() PE=() PP=()   # every box found in every window
  local np=0 nc=0 head=0 tail=0
  logo_adims
  a=$LG_FROM; b=$LG_TO; range=$(awk -v a="$a" -v b="$b" 'BEGIN{ printf "%.3f", b - a }')
  Lw=$LOGO_WINDOW
  awk -v r="$range" -v l="$Lw" 'BEGIN{ exit !(r < 2 * l) }' && Lw=$(awk -v r="$range" 'BEGIN{ l = r / 3; if (l < 1.5) l = 1.5; printf "%.2f", l }')
  K=$(awk -v l="$Lw" 'BEGIN{ k = int(l * 2.2 + 0.5); if (k < 7) k = 7; if (k % 2 == 0) k++; print k }')
  stride=$(awk -v l="$Lw" -v o="$LOGO_OVERLAP" 'BEGIN{ s = l * (100 - o) / 100; if (s < 0.5) s = 0.5; printf "%.3f", s }')
  nw=$(awk -v r="$range" -v l="$Lw" -v s="$stride" -v m="$LOGO_MAXWIN" 'BEGIN{ if (r <= l) n = 1; else n = int((r - l) / s + 0.999) + 1; if (n > m) n = m; if (n < 1) n = 1; print n }')
  # the window list in time order:  [head]  normal windows (the first starts AT the first frame, the last ends AT the end)  [tail]
  Lh=$(awk -v l="$Lw" 'BEGIN{ h = l * 0.6; if (h < 1.5) h = 1.5; printf "%.2f", h }')
  awk -v r="$range" -v l="$Lw" 'BEGIN{ exit !(r >= 4 * l) }' && { head=1; tail=1; }
  nwin=0
  if (( head )); then WS[nwin]=$a; WL[nwin]=$Lh; WK[nwin]=7; nwin=$(( nwin + 1 )); fi
  for (( k = 0; k < nw; k++ )); do
    WS[nwin]=$(awk -v a="$a" -v r="$range" -v l="$Lw" -v n="$nw" -v k="$k" 'BEGIN{ if (n == 1) printf "%.3f", a; else printf "%.3f", a + (r - l) * k / (n - 1) }')
    WL[nwin]=$Lw; WK[nwin]=$K; nwin=$(( nwin + 1 ))
  done
  if (( tail )); then WS[nwin]=$(awk -v b="$b" -v h="$Lh" 'BEGIN{ printf "%.3f", b - h }'); WL[nwin]=$Lh; WK[nwin]=7; nwin=$(( nwin + 1 )); fi
  info "  Scanning for moving logos: $nwin window(s) of ${Lw}s, ${LOGO_OVERLAP}% overlap, from the very first frame (sensitivity: $LOGO_SENS) - this takes a while ..."
  awk -v s="$stride" -v l="$Lw" 'BEGIN{ exit !(s > l * 1.05) }' && info "  (The video is long: the windows are spread over it with gaps. For a finer scan: --logo-windows N, or cut a part with -S / -E.)"
  for (( k = 0; k < nwin; k++ )); do
    spin_set $(( k * 100 / nwin )) "window $(( k + 1 ))/$nwin"
    rm -f -- "$wd/w.raw"
    fpsv=$(awk -v k="${WK[k]}" -v l="${WL[k]}" 'BEGIN{ printf "%.4f", k / l }')
    WU[k]=0
    ffmpeg -nostdin -v error -y -ss "${WS[k]}" -t "${WL[k]}" -i "$src" -an -sn -dn \
      -vf "fps=$fpsv,scale=${AW}:${AH}:flags=area,format=yuv444p" -f rawvideo "$wd/w.raw" 2>>"$LOG" || { nsk=$(( nsk + 1 )); WU[k]=1; continue; }
    logo_odd "$wd/w.raw" "$AW" "$AH"
    if (( LG_GOT < 5 )); then nsk=$(( nsk + 1 )); WU[k]=1; continue; fi
    logo_detect_core "w$k" "$wd" "$wd/w.raw" "$LG_GOT" "$AW" "$AH" 1 4; rc=$?
    (( rc == 3 )) && { nst=$(( nst + 1 )); WU[k]=1; }
    (( LOGO_DEBUG )) && printf '\n[debug] window %d start %ss len %ss rc=%d frames=%d T=%s boxes=%d:' "$k" "${WS[k]}" "${WL[k]}" "$rc" "$LG_GOT" "$DT_T" "$DT_N" >&2 \
      && for (( i = 0; i < DT_N; i++ )); do printf ' (%s,%s-%s,%s n=%s)' "${DT_X0[i]}" "${DT_Y0[i]}" "${DT_X1[i]}" "${DT_Y1[i]}" "${DT_C[i]}" >&2; done
    if (( rc != 0 )); then rm -f -- "$wd/w$k.e" "$wd/w$k.pgm"; continue; fi
    for (( i = 0; i < DT_N; i++ )); do
      logo_map "${DT_X0[i]}" "${DT_Y0[i]}" "${DT_X1[i]}" "${DT_Y1[i]}" "$AW" "$AH" 0 0 "$LG_FW" "$LG_FH"
      PX[np]=$MP_X; PY[np]=$MP_Y; PW[np]=$MP_W; PH[np]=$MP_H; PC[np]=${DT_C[i]}; PK[np]=$k
      PA[np]="${DT_X0[i]} ${DT_Y0[i]} ${DT_X1[i]} ${DT_Y1[i]} $AW $AH"; PE[np]="$wd/w$k.e"; PP[np]="$wd/w$k.pgm"; np=$(( np + 1 ))
    done
  done
  printf '\r\033[K'
  (( nst > 0 )) && info "  ($nst window(s) were mostly static scenes and were left out.)"
  (( nsk > 0 )) && (( nsk * 2 > nwin )) && warn "  Many windows could not be read ($nsk of $nwin) - the result may be incomplete."
  rm -f -- "$wd/w.raw"
  (( np > 0 )) || { rm -f -- "$wd"/w*.e "$wd"/w*.pgm; return 1; }
  # group the boxes into places (clusters)
  for (( i = 0; i < np; i++ )); do
    for (( j = 0; j < nc; j++ )); do
      if logo_boxes_alike "${PX[i]}" "${PY[i]}" "${PW[i]}" "${PH[i]}" "${CX[j]}" "${CY[j]}" "${CW[j]}" "${CH[j]}"; then break; fi
    done
    if (( j == nc )); then
      CX[nc]=${PX[i]}; CY[nc]=${PY[i]}; CW[nc]=${PW[i]}; CH[nc]=${PH[i]}; CC[nc]=${PC[i]}; CBEST[nc]=$i; CWIN[nc]=" ${PK[i]} "; nc=$(( nc + 1 ))
    else
      [[ ${CWIN[j]} == *" ${PK[i]} "* ]] || CWIN[j]+="${PK[i]} "
      if (( PC[i] > CC[j] )); then CX[j]=${PX[i]}; CY[j]=${PY[i]}; CW[j]=${PW[i]}; CH[j]=${PH[i]}; CC[j]=${PC[i]}; CBEST[j]=$i; fi
    fi
  done
  # runs: windows where a place shows up, one missed window in between does not break a run; windows in which nothing could be
  # judged (mostly static / unreadable) are bridged when the place is seen on both sides of them.
  local minspan nruns cover
  case $LOGO_SENS in low) minspan=12;; high) minspan=5;; *) minspan=8;; esac
  minspan=$(awk -v m="$minspan" -v r="$range" 'BEGIN{ if (m > r / 3) m = r / 3; printf "%.2f", m }')
  for (( j = 0; j < nc; j++ )); do
    CRUNS[j]=$(awk -v L="${CWIN[j]}" -v U="${WU[*]}" -v N="$nwin" 'BEGIN{
      n = split(L, e, " "); for (i = 1; i <= n; i++) has[e[i] + 0] = 1
      m = split(U, uu, " "); for (i = 1; i <= m; i++) if (uu[i] == 1) unk[i - 1] = 1
      out = ""; first = -1; last = -1
      for (k = 0; k <= N; k++) {
        if (k < N && (k in has)) { if (first < 0) first = k; else if (k - last > 2) {
            # a gap of unknown windows only is bridged, anything else ends the run
            ok = 1; for (g = last + 1; g < k; g++) if (!(g in unk)) ok = 0
            if (!ok) { out = out first ":" last " "; first = k } }
          last = k }
        else if (first >= 0 && k == N) { out = out first ":" last " "; first = -1 }
      }
      sub(/ $/, "", out); print out }')
    nruns=$(wc -w <<<"${CRUNS[j]}"); cover=0
    cover=$(awk -v R="${CRUNS[j]}" -v S="${WS[*]}" -v W="${WL[*]}" 'BEGIN{ split(S, s, " "); split(W, w, " "); n = split(R, r, " "); m = 0
      for (i = 1; i <= n; i++) { split(r[i], fl, ":"); c = s[fl[2] + 1] + w[fl[2] + 1] - s[fl[1] + 1]; if (c > m) m = c } printf "%.2f", m }')
    CIND[j]=$nruns; CCOV[j]=$cover
    # accepted: it stays long enough in one go (like a real logo, unlike a short still shot), or it comes back after a pause
    if awk -v c="$cover" -v m="$minspan" -v n="$nruns" 'BEGIN{ exit !(c >= m || n >= 2) }'; then CACC[j]=1; else CACC[j]=0; fi
    (( nw <= 3 )) && CACC[j]=1
    (( LOGO_DEBUG )) && printf '\n[debug] place %d at %s,%s %sx%s: runs=%s  longest=%ss  accepted=%s' "$j" "${CX[j]}" "${CY[j]}" "${CW[j]}" "${CH[j]}" "${CRUNS[j]}" "$cover" "${CACC[j]}" >&2
  done
  # a place seen only once for a short while (e.g. where a hopping logo sat during its first seconds) is accepted when it has the SIZE and the OUTLINE of a place that is accepted
  local m sim okc
  for (( j = 0; j < nc; j++ )); do
    (( CACC[j] == 0 )) || continue
    okc=0
    for (( m = 0; m < nc; m++ )); do
      (( CACC[m] == 1 )) || continue
      awk -v w1="${CW[j]}" -v h1="${CH[j]}" -v w2="${CW[m]}" -v h2="${CH[m]}" 'BEGIN{
        dw = w1 - w2; if (dw < 0) dw = -dw; dh = h1 - h2; if (dh < 0) dh = -dh
        mw = (w1 > w2 ? w1 : w2); mh = (h1 > h2 ? h1 : h2); exit !(dw <= 0.25 * mw + 2 && dh <= 0.25 * mh + 2) }' || continue
      sim=$(logo_pattern_ncc "${PE[CBEST[j]]}" "${PA[CBEST[j]]}" "${PE[CBEST[m]]}" "${PA[CBEST[m]]}")
      (( LOGO_DEBUG )) && printf '\n[debug] place %d vs accepted %d: size ok, outline similarity %s' "$j" "$m" "$sim" >&2
      if awk -v s="${sim:--1}" 'BEGIN{ exit !(s >= 0.45) }'; then okc=1; break; fi
    done
    (( okc )) && CACC[j]=1
  done
  LG_SRCVID=$src
  local first last tp ta ta0 spec raw_s raw_e idx bst runs s0 e0 s1 e1 rr kk gotit
  for (( j = 0; j < nc; j++ )); do
    (( CACC[j] == 1 )) || continue
    bst=${CBEST[j]}
    logo_add "${CX[j]}" "${CY[j]}" "${CW[j]}" "${CH[j]}" shape "${PP[bst]}" "" "${PE[bst]}" "${PA[bst]}"
    idx=$(( LG_N - 1 ))
    # every run -> a time span. Both edges: a presence scan inside the bracket the windows give (about 0.08 s accurate); when the first window of a
    # run only half-saw the logo, the next one is used; when the scan cannot confirm the logo at all, the span takes the whole bracket (better a
    # little too much than a logo left on screen).
    runs=""
    for rr in ${CRUNS[j]}; do
      first=${rr%%:*}; last=${rr##*:}
      # -- start of the run
      if (( first == 0 )); then ta0=$a; else ta0=$(awk -v s="${WS[first-1]}" -v l="${WL[first-1]}" 'BEGIN{ printf "%.3f", s + l / 2 }'); fi
      raw_s=$ta0; gotit=0
      for (( kk = first; kk <= last && kk <= first + 2; kk++ )); do
        tp=$(awk -v s="${WS[kk]}" -v l="${WL[kk]}" 'BEGIN{ printf "%.3f", s + l / 2 }')
        if (( kk == first )); then ta=$ta0; else ta=$(awk -v s="${WS[kk-1]}" -v l="${WL[kk-1]}" 'BEGIN{ printf "%.3f", s + l / 2 }'); fi
        awk -v p="$tp" -v q="$ta" 'BEGIN{ exit !(q >= p) }' && ta=$(awk -v p="$tp" 'BEGIN{ printf "%.3f", p - 0.05 }')
        if logo_track start "$idx" "$tp" "$ta" "$a"; then raw_s=$LG_EDGE; gotit=1; break; fi
      done
      (( gotit )) || raw_s=$ta0
      (( first == 0 )) && awk -v e="$raw_s" -v a="$a" 'BEGIN{ exit !(e <= a + 0.2) }' && raw_s=$a        # on from the very first frame
      # -- end of the run
      if (( last == nwin - 1 )); then ta0=$b; else ta0=$(awk -v s="${WS[last+1]}" -v l="${WL[last+1]}" 'BEGIN{ printf "%.3f", s + l / 2 }'); fi
      raw_e=$ta0; gotit=0
      for (( kk = last; kk >= first && kk >= last - 2; kk-- )); do
        tp=$(awk -v s="${WS[kk]}" -v l="${WL[kk]}" 'BEGIN{ printf "%.3f", s + l / 2 }')
        if (( kk == last )); then ta=$ta0; else ta=$(awk -v s="${WS[kk+1]}" -v l="${WL[kk+1]}" 'BEGIN{ printf "%.3f", s + l / 2 }'); fi
        awk -v p="$tp" -v q="$ta" 'BEGIN{ exit !(q <= p) }' && ta=$(awk -v p="$tp" 'BEGIN{ printf "%.3f", p + 0.05 }')
        if logo_track end "$idx" "$tp" "$ta" "$b"; then raw_e=$LG_EDGE; gotit=1; break; fi
      done
      (( gotit )) || raw_e=$ta0
      (( last == nwin - 1 )) && awk -v e="$raw_e" -v b="$b" 'BEGIN{ exit !(e >= b - 0.2) }' && raw_e=$b       # on until the very last frame
      runs+="${runs:+ }$raw_s:$raw_e"
    done
    # the very first and the very last frame are asked directly: if the logo is on there, its first / last span is stretched to reach them
    s0=$(awk -v R="$runs" 'BEGIN{ n = split(R, e, " "); m = 1e9; for (i = 1; i <= n; i++) { split(e[i], p, ":"); if (p[1] + 0 < m) m = p[1] + 0 } printf "%.3f", m }')
    e0=$(awk -v R="$runs" 'BEGIN{ n = split(R, e, " "); m = -1; for (i = 1; i <= n; i++) { split(e[i], p, ":"); if (p[2] + 0 > m) m = p[2] + 0 } printf "%.3f", m }')
    if [[ -n $runs ]]; then
      if awk -v s="$s0" -v a="$a" 'BEGIN{ exit !(s > a + 0.05) }' && logo_ncc_scan "$idx" "$a" "$(awk -v a="$a" 'BEGIN{ printf "%.3f", a + 0.3 }')" 12 \
         && awk -v v="$(awk 'NR == 1 { print $2 }' <<<"$LG_PS")" -v th="$LOGO_NCC" 'BEGIN{ exit !(v >= th) }'; then
        if logo_track start "$idx" "$a" "$s0" "$a"; then runs+=" $a:$LG_EDGE"; fi
      fi
      if awk -v e="$e0" -v b="$b" 'BEGIN{ exit !(e < b - 0.05) }' && logo_ncc_scan "$idx" "$(awk -v b="$b" 'BEGIN{ printf "%.3f", b - 0.35 }')" "$b" 12 \
         && awk -v v="$(awk 'END { print $2 }' <<<"$LG_PS")" -v th="$LOGO_NCC" 'BEGIN{ exit !(v >= th) }'; then
        if logo_track end "$idx" "$b" "$e0" "$b"; then runs+=" $LG_EDGE:$b"; fi
      fi
    fi
    # pad a little, join spans that nearly touch, drop the empty ones
    spec=$(awk -v R="$runs" -v a="$a" -v b="$b" 'BEGIN{ n = split(R, e, " "); m = 0
      for (i = 1; i <= n; i++) { split(e[i], p, ":"); s = p[1] - 0.12; t = p[2] + 0.12; if (s < a) s = a; if (t > b) t = b; if (t - s < 0.15) continue; m++; S[m] = s; T[m] = t }
      for (i = 2; i <= m; i++) { key = S[i]; kt = T[i]; j = i - 1; while (j >= 1 && S[j] > key) { S[j + 1] = S[j]; T[j + 1] = T[j]; j-- } S[j + 1] = key; T[j + 1] = kt }
      o = 0
      for (i = 1; i <= m; i++) { if (o > 0 && S[i] <= T[o] + 0.5) { if (T[i] > T[o]) T[o] = T[i] } else { o++; S[o] = S[i]; T[o] = T[i] } }
      out = ""; for (i = 1; i <= o; i++) out = out (i > 1 ? "," : "") sprintf("%.2f-%.2f", S[i], T[i]); print out }')
    # a place with no usable span at all (every run too short) is not a logo
    if [[ -z $spec ]]; then logo_del "$idx"; continue; fi
    # one span that covers (nearly) the whole range = always there
    if [[ $spec != *,* ]]; then
      s0=${spec%%-*}; e0=${spec##*-}
      awk -v ra="$s0" -v rb="$e0" -v a="$a" -v b="$b" 'BEGIN{ exit !(ra <= a + 0.5 && rb >= b - 0.5) }' && spec=""
    fi
    LG_T[idx]=$spec
  done
  LG_GAPS=0; LG_NOREF=""
  logo_fill_gaps "$src" "$Lw"
  # drop the edge / mask files of windows that were not used
  local keepf=" " u
  for (( i = 0; i < LG_N; i++ )); do keepf+="${LG_EF[i]} ${LG_SRC[i]} "; done
  for u in "$wd"/w*.e "$wd"/w*.pgm; do [[ -e $u && $keepf != *" $u "* ]] && rm -f -- "$u"; done
  (( LG_N > 0 )) || return 1
  # tighten every box / outline at (nearly) full resolution - only while the result looks right
  if (( LOGO_AUTOREFINE )); then
    for (( i = 0; i < LG_N; i++ )); do logo_autorefine "$i" "$src"; done
  fi
  return 0
}

# ------------------------------------------------------------ manual boxes, regions, masks
logo_manual() {   # LOGO_BOXES "x:y:w:h[@a-b,c-d]" (source pixels / seconds) -> instances ; rc 0 = at least one valid box
  local s spec x y w h fw=$LG_FW fh=$LG_FH
  LG_N=0
  for s in "${LOGO_BOXES[@]}"; do
    spec=""; [[ $s == *@* ]] && { spec=${s#*@}; s=${s%%@*}; }
    s=${s//,/:}
    [[ $s =~ ^([0-9]+):([0-9]+):([0-9]+):([0-9]+)$ ]] || { warn "Bad box '$s' (use X:Y:W:H in pixels)"; continue; }
    x=${BASH_REMATCH[1]}; y=${BASH_REMATCH[2]}; w=${BASH_REMATCH[3]}; h=${BASH_REMATCH[4]}
    (( x >= fw || y >= fh )) && { warn "Box '$s' is outside the ${fw}x${fh} picture."; continue; }
    (( x + w > fw )) && w=$(( fw - x )); (( y + h > fh )) && h=$(( fh - y ))
    (( w >= 8 && h >= 8 )) || { warn "Box '$s' is too small."; continue; }
    logo_add "$x" "$y" "$w" "$h" rect "" "$spec" "" ""
  done
  (( LG_N > 0 ))
}
logo_regions() {   # tight boxes -> padded regions (even-aligned), donor patches, region masks lm<i>.png inside $LGD
  local wd=$LGD i pad fw=$LG_FW fh=$LG_FH x y x2 y2 w h j k cx cy dx dy ok g=4 vfirst hfirst
  local -a cand=()
  pad=$(( fw / 80 )); (( pad < 6 )) && pad=6
  for (( i = 0; i < LG_N; i++ )); do
    x=$(( LG_BX[i] - pad )); y=$(( LG_BY[i] - pad )); x2=$(( LG_BX[i] + LG_BW[i] + pad )); y2=$(( LG_BY[i] + LG_BH[i] + pad ))
    (( x < 0 )) && x=0; (( y < 0 )) && y=0; (( x2 > fw )) && x2=$fw; (( y2 > fh )) && y2=$fh
    x=$(( x / 2 * 2 )); y=$(( y / 2 * 2 )); x2=$(( (x2 + 1) / 2 * 2 )); y2=$(( (y2 + 1) / 2 * 2 ))
    (( x2 > fw )) && x2=$(( fw / 2 * 2 )); (( y2 > fh )) && y2=$(( fh / 2 * 2 ))
    LG_RX[i]=$x; LG_RY[i]=$y; LG_RW[i]=$(( x2 - x )); LG_RH[i]=$(( y2 - y ))
  done
  for (( i = 0; i < LG_N; i++ )); do
    x=${LG_RX[i]}; y=${LG_RY[i]}; w=${LG_RW[i]}; h=${LG_RH[i]}
    rm -f -- "$wd/lm$i.png"
    if [[ ${LG_MODE[i]} == shape && -s ${LG_SRC[i]} ]]; then
      ffmpeg -nostdin -v error -y -i "${LG_SRC[i]}" \
        -vf "dilation,scale=${fw}:${fh}:flags=bilinear,lut=y='if(gt(val\\,64)\\,255\\,0)',format=gray,crop=$w:$h:$x:$y" -frames:v 1 "$wd/lm$i.png" 2>>"$LOG"
    fi
    if [[ ! -s $wd/lm$i.png ]]; then   # rectangle: white inside the box, black ring around it (the ring is what the fill reads from)
      ffmpeg -nostdin -v error -y -f lavfi -i "color=c=black:s=${w}x${h},format=gray,drawbox=x=$(( LG_BX[i] - x )):y=$(( LG_BY[i] - y )):w=${LG_BW[i]}:h=${LG_BH[i]}:color=white:t=fill" \
        -frames:v 1 "$wd/lm$i.png" 2>>"$LOG"
    fi
    [[ -s $wd/lm$i.png ]] || { err "Could not build mask $((i + 1))."; return 1; }
    # donor patch: same size, from just outside the logo, never overlapping any logo area. Prefer the side towards the picture centre.
    cx=$(( x + w / 2 )); cy=$(( y + h / 2 ))
    if (( cy < fh / 2 )); then vfirst="below above"; else vfirst="above below"; fi
    if (( cx < fw / 2 )); then hfirst="right left"; else hfirst="left right"; fi
    if (( w >= h )); then cand=($vfirst $hfirst); else cand=($hfirst $vfirst); fi
    LG_DX[i]=-1; LG_DY[i]=-1
    for k in "${cand[@]}"; do
      case $k in
        below) dx=$x; dy=$(( y + h + g ));; above) dx=$x; dy=$(( y - h - g ));;
        right) dx=$(( x + w + g )); dy=$y;;  left) dx=$(( x - w - g )); dy=$y;;
      esac
      (( dx < 0 || dy < 0 || dx + w > fw || dy + h > fh )) && continue
      ok=1
      for (( j = 0; j < LG_N; j++ )); do
        if (( dx < LG_RX[j] + LG_RW[j] + 2 && dx + w + 2 > LG_RX[j] && dy < LG_RY[j] + LG_RH[j] + 2 && dy + h + 2 > LG_RY[j] )); then ok=0; break; fi
      done
      (( ok )) && { LG_DX[i]=$dx; LG_DY[i]=$dy; break; }
    done
  done
  return 0
}
logo_enable() {   # $1 index -> LG_EN = timeline expression for the overlay ("" = always on); times are shifted to the start of the trimmed clip
  local s=${LG_T[$1]} seg a b ts=${TRIM_START:-0} e="" out
  LG_EN=""
  [[ -z $s || $LG_PV == 1 ]] && return 0
  IFS=',' read -ra segs <<<"$s"
  for seg in "${segs[@]}"; do
    a=${seg%-*}; b=${seg#*-}
    out=$(awk -v a="$a" -v b="$b" -v ts="$ts" 'BEGIN{ a -= ts; b -= ts; if (b <= 0) exit 1; if (a < 0) a = 0; printf "between(t\\,%.2f\\,%.2f)", a, b }') || continue
    e+="${e:+ + }$out"
  done
  [[ -n $e ]] && LG_EN=":enable='$e'"
  return 0
}
logo_graph() {   # $1 in-label ("" = chain input)  $2 out-label ("" = unlabeled) -> LOGO_GRAPH, for the logos listed in LG_USE
  local ins="" outl="" g="" i n=${#LG_USE[@]} nsplit cur tx S smart=0 bx by bw bh fw=$LG_FW fh=$LG_FH dwl dhl dxl dyl u k
  LG_EN=""
  [[ -n $1 ]] && ins="[$1]"; [[ -n $2 ]] && outl="[$2]"
  if (( n == 0 )); then LOGO_GRAPH=""; return 1; fi
  if [[ $LOGO_FILL == box ]]; then
    for i in "${LG_USE[@]}"; do
      bx=${LG_BX[i]}; by=${LG_BY[i]}; bw=${LG_BW[i]}; bh=${LG_BH[i]}
      (( bx < 1 )) && { bw=$(( bw - 1 + bx )); bx=1; }; (( by < 1 )) && { bh=$(( bh - 1 + by )); by=1; }
      (( bx + bw > fw - 1 )) && bw=$(( fw - 1 - bx )); (( by + bh > fh - 1 )) && bh=$(( fh - 1 - by ))
      logo_enable "$i"
      g+="${g:+,}delogo=x=$bx:y=$by:w=$bw:h=$bh${LG_EN}"
    done
    LOGO_GRAPH="${ins}${g}${outl}"; return 0
  fi
  [[ $LOGO_FILL == smart ]] && smart=1
  nsplit=$(( 1 + n ))
  for i in "${LG_USE[@]}"; do (( smart && LG_DX[i] >= 0 )) && nsplit=$(( nsplit + 1 )); done
  g="${ins}split=${nsplit}[base]"
  for i in "${LG_USE[@]}"; do
    g+="[r$i]"; (( smart && LG_DX[i] >= 0 )) && g+="[d$i]"
  done
  g+=";"
  for i in "${LG_USE[@]}"; do
    S=$(( (LG_RW[i] < LG_RH[i] ? LG_RW[i] : LG_RH[i]) / 20 )); (( S < 2 )) && S=2; (( S > 6 )) && S=6
    # smooth base fill: "smart" = delogo's edge-to-edge interpolation (most accurate on gradients / grain),
    # "simple" = removelogo (follows the outline). Either way only the logo's own pixels are used later (mask).
    g+="[r$i]crop=${LG_RW[i]}:${LG_RH[i]}:${LG_RX[i]}:${LG_RY[i]},"
    dwl=${LG_BW[i]}; dhl=${LG_BH[i]}; dxl=$(( LG_BX[i] - LG_RX[i] )); dyl=$(( LG_BY[i] - LG_RY[i] ))
    (( dxl < 1 )) && { dwl=$(( dwl - 1 + dxl )); dxl=1; }; (( dyl < 1 )) && { dhl=$(( dhl - 1 + dyl )); dyl=1; }
    (( dxl + dwl > LG_RW[i] - 1 )) && dwl=$(( LG_RW[i] - 1 - dxl )); (( dyl + dhl > LG_RH[i] - 1 )) && dhl=$(( LG_RH[i] - 1 - dyl ))
    if (( smart && dwl >= 4 && dhl >= 4 )); then g+="delogo=x=$dxl:y=$dyl:w=$dwl:h=$dhl,gblur=sigma=1.5"
    elif (( smart )); then g+="removelogo=f=lm$i.png,gblur=sigma=$S"
    else g+="removelogo=f=lm$i.png"; fi
    g+="[lf$i];"
    tx="[lf$i]"
    if (( smart && LG_DX[i] >= 0 )); then
      g+="[d$i]crop=${LG_RW[i]}:${LG_RH[i]}:${LG_DX[i]}:${LG_DY[i]},split[p$i][q$i];[q$i]gblur=sigma=$S[pb$i];"
      g+="[p$i][pb$i]blend=all_expr='128+clip(A-B\\,-$LOGO_TEX_CLIP\\,$LOGO_TEX_CLIP)'[hp$i];"
      g+="[lf$i][hp$i]blend=all_expr='clip(A+(B-128)*$LOGO_TEX_K\\,0\\,255)'[tx$i];"
      tx="[tx$i]"
    fi
    g+="movie=lm$i.png,format=gray,gblur=sigma=1[m$i];${tx}format=yuva420p[tf$i];[tf$i][m$i]alphamerge[ta$i];"
  done
  cur=base; k=0
  for i in "${LG_USE[@]}"; do
    k=$(( k + 1 )); logo_enable "$i"
    if (( k == n )); then g+="[$cur][ta$i]overlay=${LG_RX[i]}:${LG_RY[i]}:format=auto${LG_EN}${outl}"
    else g+="[$cur][ta$i]overlay=${LG_RX[i]}:${LG_RY[i]}:format=auto${LG_EN}[o$i];"; cur="o$i"; fi
  done
  LOGO_GRAPH=$g
}

# ------------------------------------------------------------ preview with numbers
logo_badge() {   # $1 number (0-9) $2 x $3 y $4 cell -> drawbox filters (with leading comma): a red badge with a white digit
  local n=$(( $1 % 10 )) x=$2 y=$3 c=$4 pat r col s
  case $n in
    0) pat=111101101101111;; 1) pat=010110010010111;; 2) pat=111001111100111;; 3) pat=111001111001111;; 4) pat=101101111001001;;
    5) pat=111100111001111;; 6) pat=111100111101111;; 7) pat=111001001001001;; 8) pat=111101111101111;; *) pat=111101111001111;;
  esac
  s=",drawbox=x=$x:y=$y:w=$(( 5 * c )):h=$(( 7 * c )):color=red:t=fill"
  for (( r = 0; r < 5; r++ )); do
    for (( col = 0; col < 3; col++ )); do
      [[ ${pat:$(( r * 3 + col )):1} == 1 ]] && s+=",drawbox=x=$(( x + c + col * c )):y=$(( y + c + r * c )):w=$c:h=$c:color=white:t=fill"
    done
  done
  printf '%s' "$s"
}
logo_active_at() {   # $1 index $2 time -> 0 when that logo is on at that time
  local s=${LG_T[$1]} seg a b
  [[ -z $s ]] && return 0
  IFS=',' read -ra segs <<<"$s"
  for seg in "${segs[@]}"; do
    a=${seg%-*}; b=${seg#*-}
    awk -v t="$2" -v a="$a" -v b="$b" 'BEGIN{ exit !(t >= a && t <= b) }' && return 0
  done
  return 1
}
logo_t_mid() {   # $1 index -> a time at which that logo is there (middle of its longest span; 35 % of the range for always-on logos)
  local s=${LG_T[$1]}
  awk -v s="$s" -v a="$LG_FROM" -v b="$LG_TO" 'BEGIN{
    if (s == "") { printf "%.2f", a + (b - a) * 0.35; exit }
    n = split(s, p, ","); best = -1; bl = -1
    for (i = 1; i <= n; i++) { split(p[i], ab, "-"); l = ab[2] - ab[1]; if (l > bl) { bl = l; best = (ab[1] + ab[2]) / 2 } }
    printf "%.2f", best }'
}
logo_row() {   # $1 src $2 time $3 out.png $4.. logo indexes -> left: red numbered boxes, right: after removal
  local src=$1 t=$2 out=$3 i box="" th c bx by
  shift 3
  LG_USE=("$@"); LG_PV=1
  th=$(( LG_FW / 400 + 2 )); c=$(( LG_FH / 90 )); (( c < 3 )) && c=3
  for i in "$@"; do
    box+=",drawbox=x=${LG_BX[i]}:y=${LG_BY[i]}:w=${LG_BW[i]}:h=${LG_BH[i]}:color=red@0.9:t=$th"
    by=$(( LG_BY[i] - 7 * c )); (( by < 0 )) && by=${LG_BY[i]}
    box+=$(logo_badge $(( i + 1 )) "${LG_BX[i]}" "$by" "$c")
  done
  logo_graph "w" "r"
  ( cd "$LGD" && ffmpeg -nostdin -v error -y -ss "$t" -i "$src" -frames:v 1 \
      -filter_complex "[0:v]split=2[o][w];[o]null${box}[l];${LOGO_GRAPH};[l]scale=-2:360[l2];[r]scale=-2:360[r2];[l2][r2]hstack" "$out" 2>>"$LOG" )
  LG_PV=0
  [[ -s $out ]]
}
logo_make_preview() {   # $1 src $2 out.png -> one row per time at which some logos are on (up to 5 rows), stacked
  local src=$1 out=$2 i j t r=0 nr
  local -a cov=() rows=() set=() inputs=()
  [[ $src == /* ]] || src="$PWD/$src"
  [[ $out == /* ]] || out="$PWD/$out"
  (( LG_N > 0 )) || return 1
  for (( i = 0; i < LG_N && r < 5; i++ )); do
    [[ -n ${cov[i]-} ]] && continue
    t=$(logo_t_mid "$i"); set=()
    for (( j = 0; j < LG_N; j++ )); do
      if logo_active_at "$j" "$t"; then set+=("$j"); cov[j]=1; fi
    done
    cov[i]=1
    [[ " ${set[*]} " == *" $i "* ]] || set+=("$i")
    logo_row "$src" "$t" "$LGD/row$r.png" "${set[@]}" || { warn "  Preview row $((r + 1)) failed."; continue; }
    rows+=("$LGD/row$r.png"); r=$(( r + 1 ))
  done
  nr=${#rows[@]}
  (( nr > 0 )) || return 1
  if (( nr == 1 )); then cp -f -- "${rows[0]}" "$out"
  else
    for i in "${rows[@]}"; do inputs+=(-i "$i"); done
    ffmpeg -nostdin -v error -y "${inputs[@]}" -filter_complex "vstack=inputs=$nr" -frames:v 1 "$out" 2>>"$LOG"
  fi
  [[ -s $out ]]
}
logo_where() {   # $1 index -> "top-left" ...
  local cx=$(( LG_BX[$1] + LG_BW[$1] / 2 )) cy=$(( LG_BY[$1] + LG_BH[$1] / 2 )) v h
  if (( cy * 3 < LG_FH )); then v=top; elif (( cy * 3 > LG_FH * 2 )); then v=bottom; else v=middle; fi
  if (( cx * 3 < LG_FW )); then h=left; elif (( cx * 3 > LG_FW * 2 )); then h=right; else h=centre; fi
  printf '%s-%s' "$v" "$h"
}
logo_list() {
  local i
  info "  Logo area(s) to remove (the numbers are on the preview picture):"
  for (( i = 0; i < LG_N; i++ )); do
    printf '    %d) %-13s x=%s y=%s  %sx%s px  [%s]%s%s\n' $(( i + 1 )) "$(logo_where "$i")" "${LG_BX[i]}" "${LG_BY[i]}" "${LG_BW[i]}" "${LG_BH[i]}" \
      "$( [[ ${LG_MODE[i]} == shape ]] && echo outline || echo box )" \
      "$( [[ -n ${LG_T[i]} ]] && printf '   only at %s s' "${LG_T[i]}" )" \
      "$( (( LG_DX[i] >= 0 )) || printf '   (no texture donor next to it)' )"
  done
}
logo_refresh() {   # rebuild regions + masks and redraw the preview ; $1 src ; $2 = "open" to show it
  logo_regions || return 1
  if [[ -n $LG_PREV ]]; then
    if logo_make_preview "$1" "$LG_PREV"; then
      LOGO_PREVIEW_FILE=$LG_PREV; info "  Preview (left: boxes with numbers, right: after removal): $(pretty "$LG_PREV")"
      [[ ${2:-} == open ]] && (( LOGO_AUTOOPEN )) && open_file "$LG_PREV"
    else warn "  Could not make the preview picture."; fi
  fi
  return 0
}

# ------------------------------------------------------------ editing (type the logo's number)
logo_refine() {   # $1 index $2 src -> look again, finer, around that logo: new tight box + outline
  local i=$1 src=$2 rx ry rw rh ex ey x2 y2 AW AH rc fw=$LG_FW fh=$LG_FH sv_sens=$LOGO_SENS got x y w h px py
  ex=$(( LG_BW[i] * 4 / 10 )); ey=$(( LG_BH[i] * 4 / 10 )); (( ex < 24 )) && ex=24; (( ey < 24 )) && ey=24
  rx=$(( LG_BX[i] - ex )); ry=$(( LG_BY[i] - ey )); x2=$(( LG_BX[i] + LG_BW[i] + ex )); y2=$(( LG_BY[i] + LG_BH[i] + ey ))
  (( rx < 0 )) && rx=0; (( ry < 0 )) && ry=0; (( x2 > fw )) && x2=$fw; (( y2 > fh )) && y2=$fh
  rx=$(( rx / 2 * 2 )); ry=$(( ry / 2 * 2 )); rw=$(( (x2 - rx) / 2 * 2 )); rh=$(( (y2 - ry) / 2 * 2 ))
  (( rw >= 32 && rh >= 32 )) || { (( LG_QUIET )) || warn "  Region too small to re-check."; return 1; }
  AW=$rw; (( AW > 480 )) && AW=480; AH=$(( (rh * AW + rw / 2) / rw )); (( AW % 2 )) && AW=$(( AW - 1 )); (( AH % 2 )) && AH=$(( AH + 1 ))
  (( LG_QUIET )) || info "  Looking again, finer, around logo $((i + 1)) ..."
  logo_sample_at "$src" "$LGD/rs.raw" "$AW" "$AH" "crop=$rw:$rh:$rx:$ry," < <(logo_times 21 "${LG_T[i]}")
  (( LG_GOT >= 9 )) || { (( LG_QUIET )) || warn "  Could not read enough frames."; return 1; }
  logo_odd "$LGD/rs.raw" "$AW" "$AH"
  LOGO_SENS=high
  logo_detect_core "rf$i" "$LGD" "$LGD/rs.raw" "$LG_GOT" "$AW" "$AH" 0 8; rc=$?
  LOGO_SENS=$sv_sens
  rm -f -- "$LGD/rs.raw"
  (( rc == 0 )) || { (( LG_QUIET )) || warn "  Nothing sharper found there - the box is unchanged."; return 1; }
  # a logo often consists of separate pieces (symbol + text): take the union of every sizeable piece
  local k mx=0 ux0=999999 uy0=999999 ux1=-1 uy1=-1
  for (( k = 0; k < DT_N; k++ )); do (( DT_C[k] > mx )) && mx=${DT_C[k]}; done
  for (( k = 0; k < DT_N; k++ )); do
    (( DT_C[k] * 100 >= mx * 15 )) || continue
    (( DT_X0[k] < ux0 )) && ux0=${DT_X0[k]}; (( DT_Y0[k] < uy0 )) && uy0=${DT_Y0[k]}
    (( DT_X1[k] > ux1 )) && ux1=${DT_X1[k]}; (( DT_Y1[k] > uy1 )) && uy1=${DT_Y1[k]}
  done
  logo_map "$ux0" "$uy0" "$ux1" "$uy1" "$AW" "$AH" "$rx" "$ry" "$rw" "$rh"
  local newm="$LGD/rm${i}_$RANDOM.png"
  ffmpeg -nostdin -v error -y -i "$LGD/rf$i.pgm" \
    -vf "dilation,scale=${rw}:${rh}:flags=bilinear,lut=y='if(gt(val\\,64)\\,255\\,0)',format=gray,pad=${fw}:${fh}:${rx}:${ry}:black" -frames:v 1 "$newm" 2>>"$LOG"
  [[ -s $newm ]] || { (( LG_QUIET )) || warn "  Could not build the new outline."; return 1; }
  LG_BX[i]=$MP_X; LG_BY[i]=$MP_Y; LG_BW[i]=$MP_W; LG_BH[i]=$MP_H; LG_SRC[i]=$newm; LG_MODE[i]=shape
  (( LG_QUIET )) || ok "  Logo $((i + 1)) re-checked: x=$MP_X y=$MP_Y ${MP_W}x${MP_H} px"
  return 0
}
logo_autorefine() {   # $1 index $2 src -> the same "look again, finer" the editor offers, done by itself for every logo found:
                      # a tighter box + a sharper outline (less of the picture gets repainted). The old box stays when the new one looks wrong.
  local i=$1 src=$2 ox=${LG_BX[$1]} oy=${LG_BY[$1]} ow=${LG_BW[$1]} oh=${LG_BH[$1]} om=${LG_MODE[$1]} os=${LG_SRC[$1]} ix iy inter un nx ny nw nh
  (( LOGO_AUTOREFINE )) || return 1
  [[ $LG_NOREF == *" $i "* ]] && return 0
  LG_QUIET=1
  if ! logo_refine "$i" "$src"; then LG_QUIET=0; return 1; fi
  LG_QUIET=0
  nx=${LG_BX[i]}; ny=${LG_BY[i]}; nw=${LG_BW[i]}; nh=${LG_BH[i]}
  ix=$(( ( ox + ow < nx + nw ? ox + ow : nx + nw ) - ( ox > nx ? ox : nx ) )); iy=$(( ( oy + oh < ny + nh ? oy + oh : ny + nh ) - ( oy > ny ? oy : ny ) ))
  inter=0; (( ix > 0 && iy > 0 )) && inter=$(( ix * iy ))
  un=$(( ow * oh + nw * nh - inter ))
  # accepted only when it is the same logo (overlap), not much bigger, and not shrunk to a fragment
  if (( un > 0 && (inter * 100 >= un * 45 || inter * 100 >= nw * nh * 92) && nw * nh <= ow * oh * 13 / 10 && nw * nh * 100 >= ow * oh * 35 )); then
    (( LOGO_DEBUG )) && printf '\n[debug] logo %d refined: %sx%s+%s+%s -> %sx%s+%s+%s' "$(( i + 1 ))" "$ow" "$oh" "$ox" "$oy" "$nw" "$nh" "$nx" "$ny" >&2
    return 0
  fi
  LG_BX[i]=$ox; LG_BY[i]=$oy; LG_BW[i]=$ow; LG_BH[i]=$oh; LG_MODE[i]=$om; LG_SRC[i]=$os
  (( LOGO_DEBUG )) && printf '\n[debug] logo %d: refined box rejected (%sx%s+%s+%s)' "$(( i + 1 ))" "$nw" "$nh" "$nx" "$ny" >&2
  return 1
}
logo_clamp() {   # $1 index: keep the box inside the picture and at least 8x8
  local i=$1 fw=$LG_FW fh=$LG_FH
  (( LG_BW[i] < 8 )) && LG_BW[i]=8; (( LG_BH[i] < 8 )) && LG_BH[i]=8
  (( LG_BW[i] > fw )) && LG_BW[i]=$fw; (( LG_BH[i] > fh )) && LG_BH[i]=$fh
  (( LG_BX[i] < 0 )) && LG_BX[i]=0; (( LG_BY[i] < 0 )) && LG_BY[i]=0
  (( LG_BX[i] + LG_BW[i] > fw )) && LG_BX[i]=$(( fw - LG_BW[i] )); (( LG_BY[i] + LG_BH[i] > fh )) && LG_BY[i]=$(( fh - LG_BH[i] ))
  return 0
}
logo_edit_one() {   # $1 index $2 src -> interactive editor for one logo ; rc 1 = the logo was deleted
  local i=$1 src=$2 ans cmd a1 a2 step n x y w h changed
  while true; do
    x=${LG_BX[i]}; y=${LG_BY[i]}; w=${LG_BW[i]}; h=${LG_BH[i]}
    step=$(( (w > h ? w : h) / 10 )); (( step < 4 )) && step=4
    printf '\n  %sLogo %d%s: x=%s y=%s  %sx%s px   [%s]%s   (picture %sx%s)\n' "$C_B" $(( i + 1 )) "$C_0" "$x" "$y" "$w" "$h" \
      "$( [[ ${LG_MODE[i]} == shape ]] && echo "outline" || echo "box" )" "${LG_T[i]:+  only at ${LG_T[i]} s}" "$LG_FW" "$LG_FH"
    echo "   +  /  -          grow / shrink the red box on all sides (+ 20 = by 20 px; default $step)"
    echo "   l+ l- r+ r- t+ t- b+ b-   move one edge (left, right, top, bottom) out / in"
    echo "   m DX DY          move the box     box X:Y:W:H   set it exactly"
    echo "   r                look again, finer, around this logo (new outline)"
    echo "   time A-B[,C-D]   remove it only in these seconds (blank after 'time' = always)"
    echo "   d                delete this logo     Enter = done"
    ans=$(ask "Logo $(( i + 1 ))" "")
    [[ -z $ans ]] && return 0
    read -r cmd a1 a2 <<<"$ans"
    changed=0
    case ${cmd,,} in
      +|-)  n=${a1:-$step}; [[ $n =~ ^[0-9]+$ ]] || n=$step
            if [[ $cmd == + ]]; then LG_BX[i]=$(( x - n )); LG_BY[i]=$(( y - n )); LG_BW[i]=$(( w + 2 * n )); LG_BH[i]=$(( h + 2 * n ))
            else LG_BX[i]=$(( x + n )); LG_BY[i]=$(( y + n )); LG_BW[i]=$(( w - 2 * n )); LG_BH[i]=$(( h - 2 * n )); fi
            changed=1;;
      l+|l-|r+|r-|t+|t-|b+|b-)
            n=${a1:-$step}; [[ $n =~ ^[0-9]+$ ]] || n=$step
            case ${cmd,,} in
              l+) LG_BX[i]=$(( x - n )); LG_BW[i]=$(( w + n ));;  l-) LG_BX[i]=$(( x + n )); LG_BW[i]=$(( w - n ));;
              r+) LG_BW[i]=$(( w + n ));;                          r-) LG_BW[i]=$(( w - n ));;
              t+) LG_BY[i]=$(( y - n )); LG_BH[i]=$(( h + n ));;  t-) LG_BY[i]=$(( y + n )); LG_BH[i]=$(( h - n ));;
              b+) LG_BH[i]=$(( h + n ));;                          b-) LG_BH[i]=$(( h - n ));;
            esac
            changed=1;;
      m)    if [[ $a1 =~ ^-?[0-9]+$ && $a2 =~ ^-?[0-9]+$ ]]; then LG_BX[i]=$(( x + a1 )); LG_BY[i]=$(( y + a2 )); changed=1
            else warn "  Use:  m DX DY   (pixels, may be negative)"; fi;;
      box)  a1=${a1//,/:}
            if [[ $a1 =~ ^([0-9]+):([0-9]+):([0-9]+):([0-9]+)$ ]]; then LG_BX[i]=${BASH_REMATCH[1]}; LG_BY[i]=${BASH_REMATCH[2]}; LG_BW[i]=${BASH_REMATCH[3]}; LG_BH[i]=${BASH_REMATCH[4]}; changed=1
            else warn "  Use:  box X:Y:W:H"; fi;;
      r)    if logo_refine "$i" "$src"; then logo_refresh "$src" open; fi; continue;;
      time) if [[ -z $a1 ]]; then LG_T[i]=""; changed=2
            elif [[ ${a1}${a2:+,$a2} =~ ^[0-9.]+-[0-9.]+(,[0-9.]+-[0-9.]+)*$ ]]; then LG_T[i]=${a1}${a2:+,$a2}; changed=2
            else warn "  Use:  time 4-12   or   time 4-12,30-41   (seconds)"; fi;;
      d)    logo_del "$i"; logo_refresh "$src" open; return 1;;
      *)    warn "  Not understood: $ans";;
    esac
    if (( changed == 1 )); then LG_MODE[i]=rect; logo_clamp "$i"; fi      # the red box itself is now exactly what gets removed
    (( changed )) && logo_refresh "$src" open
  done
}

# ------------------------------------------------------------ the whole flow for one video
logo_prepare() {   # $1 src -> LGD with masks, LG_* filled. rc 0 = go, 1 = nothing to do (message shown), 2 = error
  local src=$1 rc ans i dir base man tries=0 n
  LG_N=0; LGD=""; LOGO_GRAPH=""; LG_USE=(); LG_PREV=""; LG_PV=0
  LG_BX=(); LG_BY=(); LG_BW=(); LG_BH=(); LG_MODE=(); LG_SRC=(); LG_T=(); LG_EF=(); LG_AB=()
  logo_caps || return 2
  logo_dims "$src" || { err "Cannot read the picture size of: $(basename -- "$src")"; return 2; }
  LG_FROM=${TRIM_START:-0}; LG_TO=${TRIM_END:-$DUR}
  awk -v a="$LG_FROM" -v b="$LG_TO" 'BEGIN{ exit !(b - a >= 1) }' || { LG_FROM=0; LG_TO=$DUR; }
  mkdir -p "$CONF_DIR" 2>/dev/null
  LGD=$(mktemp -d) || { err "Cannot create temp dir."; return 2; }
  local -a keep=("${LOGO_BOXES[@]}")
  LG_SRCVID=$src
  while true; do
    tries=$(( tries + 1 )); LG_N=0
    if (( ${#LOGO_BOXES[@]} )); then
      if ! logo_manual; then err "No valid box given."; rm -rf -- "$LGD"; LGD=""; LOGO_BOXES=("${keep[@]}"); return 2; fi
    else
      if [[ $LOGO_TYPE == moving ]]; then logo_detect_moving "$src" "$LGD"; rc=$?; else logo_detect_fixed "$src" "$LGD"; rc=$?; fi
      if (( rc == 2 )); then rm -rf -- "$LGD"; LGD=""; return 2; fi
      if (( rc == 1 )); then
        warn "  No $LOGO_TYPE logo found in $(basename -- "$src")."
        if (( LOGO_CONFIRM )) && (( tries < 3 )) && [[ -z $ASK_MEMO_DIR ]]; then
          info "  Frame size: ${LG_FW}x${LG_FH}.  Type the logo's box as X:Y:W:H in pixels (blank = skip this video)."
          man=$(ask "Box" "")
          if [[ -n $man ]]; then LOGO_BOXES=("$man"); continue; fi
        fi
        rm -rf -- "$LGD"; LGD=""; return 1
      fi
    fi
    break
  done
  dir=${OUTDIR:-$(dirname -- "$src")}; base=$(basename -- "$src"); base=${base%.*}
  (( LOGO_PREVIEW || LOGO_CONFIRM )) && LG_PREV=$(unique_file "$dir" "${base}_logo_preview" png)
  logo_refresh "$src" || { rm -rf -- "$LGD"; LGD=""; LOGO_BOXES=("${keep[@]}"); return 2; }
  logo_list
  if (( LOGO_CONFIRM )) && (( ${#LOGO_BOXES[@]} == 0 )); then
    if [[ -n $ASK_MEMO_DIR ]]; then     # several videos at once: one answer for all (no editing)
      ans=$(ask "Remove these?  (y / n)" "y"); [[ ${ans,,} == n* ]] && { rm -rf -- "$LGD"; LGD=""; return 1; }
    else
      [[ -n $LG_PREV && -s $LG_PREV ]] && (( LOGO_AUTOOPEN )) && open_file "$LG_PREV"
      while true; do
        ans=$(ask "Remove these?  y = yes   n = skip   1-$LG_N = edit that logo   a = add a box   f = look again, finer   p = open the preview" "y")
        case ${ans,,} in
          y*|"") break;;
          n*) rm -rf -- "$LGD"; LGD=""; LOGO_BOXES=("${keep[@]}"); return 1;;
          p*) [[ -n $LG_PREV ]] && open_file "$LG_PREV";;
          a*) man=$(ask "New box X:Y:W:H  (optional seconds after @, e.g. 100:40:200:60@5-12)" "")
              if [[ -n $man ]]; then
                local sv=("${LOGO_BOXES[@]}") n0=$LG_N spec=""
                [[ $man == *@* ]] && { spec=${man#*@}; man=${man%%@*}; }
                man=${man//,/:}
                if [[ $man =~ ^([0-9]+):([0-9]+):([0-9]+):([0-9]+)$ ]]; then
                  logo_add "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${BASH_REMATCH[4]}" rect "" "$spec" "" ""
                  logo_clamp $(( LG_N - 1 )); logo_refresh "$src" open; logo_list
                else warn "  Use X:Y:W:H"; fi
              fi;;
          f*) info "  Looking again with a finer, more sensitive scan (your edits are replaced) ..."
              LOGO_FINE=1; local sv_s=$LOGO_SENS; LOGO_SENS=high; LG_N=0
              if [[ $LOGO_TYPE == moving ]]; then logo_detect_moving "$src" "$LGD"; else logo_detect_fixed "$src" "$LGD"; fi
              LOGO_SENS=$sv_s; LOGO_FINE=0
              if (( LG_N == 0 )); then warn "  Still nothing found."; rm -rf -- "$LGD"; LGD=""; return 1; fi
              logo_refresh "$src" open; logo_list;;
          [0-9]*) n=${ans%% *}
              if [[ $n =~ ^[0-9]+$ ]] && (( n >= 1 && n <= LG_N )); then
                logo_edit_one $(( n - 1 )) "$src"; logo_list
                if (( LG_N == 0 )); then warn "  No logo left - nothing to remove."; rm -rf -- "$LGD"; LGD=""; LOGO_BOXES=("${keep[@]}"); return 1; fi
              else warn "  There is no logo $n."; fi;;
        esac
      done
    fi
  fi
  LOGO_BOXES=("${keep[@]}")
  return 0
}
logo_install() {   # $1 = the encoder's working dir -> copies the masks in, builds LOGO_GRAPH, removes $LGD
  local i a b s seg ts=${TRIM_START:-0} te=${TRIM_END:-$DUR} on
  LG_USE=(); LG_PV=0
  for (( i = 0; i < LG_N; i++ )); do
    if [[ -z ${LG_T[i]} ]]; then LG_USE+=("$i"); continue; fi
    on=0; IFS=',' read -ra segs <<<"${LG_T[i]}"
    for seg in "${segs[@]}"; do
      a=${seg%-*}; b=${seg#*-}
      awk -v a="$a" -v b="$b" -v ts="$ts" -v te="$te" 'BEGIN{ exit !(b > ts && a < te) }' && on=1
    done
    (( on )) && LG_USE+=("$i")
  done
  for i in "${LG_USE[@]}"; do cp -f -- "$LGD/lm$i.png" "$1/lm$i.png"; done
  rm -rf -- "$LGD"; LGD=""
  if (( ${#LG_USE[@]} == 0 )); then warn "  None of the logos is on in this part of the video."; LOGO_GRAPH=""; return 0; fi
  logo_graph "" ""
}
logo_defaults() {   # the dedicated tool keeps the picture quality (explicit options still win)
  CODEC=x264; CRF=17; SPEED=fast; HEIGHT=0; FPS=0; AUDIO=copy; TARGET_MB=0; SUFFIX="_nologo"; PRESET_NAME="logo-removal"
  [[ -z $SUB_FILE ]] && SUB_MODE=off      # no hunting for a matching .srt (an explicit --srt FILE still works)
}
logo_detect_report() {   # vc --logo-detect FILE: shows where the logos are, writes the preview, encodes nothing
  local f rc
  for f in "$@"; do
    printf '\n%s== Logo finder (%s): %s ==%s\n' "$C_B" "$LOGO_TYPE" "$(basename -- "$f")" "$C_0"
    probe "$f" || continue
    LOGO_PREVIEW=1
    logo_prepare "$f"; rc=$?
    (( rc == 0 )) && { ok "Found $LG_N logo area(s)."; rm -rf -- "$LGD"; LGD=""; }
  done
}
logo_tool_one() {   # menu tool: one video (pick_target / FORCE_TARGET) with questions
  local src sv_c sv_q sv_s sv_h sv_f sv_a sv_t sv_x sv_n sv_pn sv_p sv_cf sv_ty sv_sm t
  pick_target || return 1; src=$PICK_RESULT
  echo " 1) fixed logo   - stays in one place (default)"
  echo " 2) moving logo  - hops between places / comes and goes (slower scan)"
  t=$(ask "Which kind" "1")
  sv_c=$CODEC; sv_q=$CRF; sv_s=$SPEED; sv_h=$HEIGHT; sv_f=$FPS; sv_a=$AUDIO; sv_t=$TARGET_MB; sv_x=$SUFFIX; sv_pn=$PRESET_NAME; sv_p=$PARALLEL_JOBS; sv_cf=$LOGO_CONFIRM; sv_ty=$LOGO_TYPE; sv_sm=$SUB_MODE
  logo_defaults; PARALLEL_JOBS=1; LOGO_MODE=1; LOGO_CONFIRM=1
  [[ $t == 2 ]] && LOGO_TYPE=moving || LOGO_TYPE=fixed
  local -a saved=("${SELECTED[@]}")
  SELECTED=("$src"); run_batch; sv_n=$?
  SELECTED=("${saved[@]}")
  LOGO_MODE=0; LOGO_CONFIRM=$sv_cf; LOGO_TYPE=$sv_ty; PARALLEL_JOBS=$sv_p; SUB_MODE=$sv_sm
  CODEC=$sv_c; CRF=$sv_q; SPEED=$sv_s; HEIGHT=$sv_h; FPS=$sv_f; AUDIO=$sv_a; TARGET_MB=$sv_t; SUFFIX=$sv_x; PRESET_NAME=$sv_pn
  return $sv_n
}
logo_pick_ext() { local e=${1##*.}; e=${e,,}; (( LOGO_KEEPEXT )) || return 0; case $e in mp4|mkv|mov) OUT_EXT=$e;; esac; }   # the logo tool keeps the container of the source

# ================================================================ FRAME STABILIZER (v3.6.0)
# vc --frame-stab MODE FILE
#   Finds a frame / screen / sheet of paper (any four-sided object) in the picture, follows it in EVERY picture (sub-pixel edge
#   tracking, no GPU, no python: ffmpeg + awk) and then, by mode:
#     inplace  the frame is steadied (it follows only its own slow path), the rest of the picture is left as it is
#     crop     the output is only the frame's content - straightened (perspective removed) and perfectly still
#     lock     the frame is locked in one place, the rest of the scene moves around it (what is uncovered: black or transparent)
#     isolate  like lock, but only the frame's content is kept; everything outside is black or transparent
#     global   no frame: the whole picture is steadied (vidstab, or deshake when this ffmpeg has no vidstab)
FS_MODE=""; FS_BG=black; FS_SMOOTH=""; FS_INSET=0; FS_MARGIN=""; FS_ASPECT=""; FS_CORNERS=""; FS_PICK=1; FS_DETAIL=normal
FS_CONFIRM=0; FS_PREVIEW=0; FS_DETECT_ONLY=0; FS_KEEPEXT=1; FS_GRAPH=""; FS_ALPHA=0; FSD=""; FS_PREV=""; FS_AW=0; FS_AH=0; FS_BAND=10
FS_TRF=0; FS_NQ=0; FS_MQ=""; FS_INFO=""; FS_PICKED=0
FS_QC=(); FS_QS=()
fs_awk_write() {   # $1 dir -> the two awk programs (kept inside this file, so vc stays ONE file)
  cat > "$1/fs_track.awk" <<'FS_AWK_TRACK_EOF'
# fs_track.awk - find a frame / screen / sheet (a four-sided object) in the first picture and follow it in every picture.
#   input : rows of AW gray values (od -An -v -tu1 -w AW), AH rows per picture
#   -v AW= -v AH=   analysis picture size
#   -v SEED="x0 y0 x1 y1 x2 y2 x3 y3"   (optional) start corners TL TR BR BL in analysis pixels (skips the search)
#   -v BAND=10      how far (pixels, analysis size) an edge may move between two pictures
#   -v MODE=track|detect   detect = only the search on picture 1, prints "Q x0 y0 ... score"
#   output: "T n x0 y0 x1 y1 x2 y2 x3 y3 conf" for every picture (corners TL TR BR BL), conf 0..1
function floor_(v) { return (v >= 0) ? int(v) : (int(v) == v ? v : int(v) - 1) }
function abs_(v) { return v < 0 ? -v : v }
function img(x, y,    ix, iy, fx, fy, i) {       # bilinear value, pixel centres at +0.5
  x -= 0.5; y -= 0.5
  if (x < 0) x = 0; if (y < 0) y = 0; if (x > AW - 1.001) x = AW - 1.001; if (y > AH - 1.001) y = AH - 1.001
  ix = int(x); iy = int(y); fx = x - ix; fy = y - iy; i = iy * AW + ix
  return (P[i] * (1 - fx) + P[i + 1] * fx) * (1 - fy) + (P[i + AW] * (1 - fx) + P[i + AW + 1] * fx) * fy
}
# ---- a line: n . p = c  (unit normal)
function inter(n1x, n1y, c1, n2x, n2y, c2,    det) {
  det = n1x * n2y - n1y * n2x
  if (abs_(det) < 1e-6) { IX = -1e9; IY = -1e9; return 0 }
  IX = (c1 * n2y - c2 * n1y) / det; IY = (n1x * c2 - n2x * c1) / det
  return 1
}
function pi_() { return 3.14159265358979 }
# ------------------------------------------------------------------ search on one picture
function detect(    i, x, y, gx, gy, mag, hist, b, tot, acc_t, T, ang, th, rho, d, dth, key, k, nl, best, bk, v, nx_, ny_, a1, a2, nn) {
  # gradient
  for (i = 0; i < 64; i++) hist[i] = 0
  tot = 0
  for (y = 1; y < AH - 1; y++) for (x = 1; x < AW - 1; x++) {
    i = y * AW + x
    gx = (P[i - AW + 1] + 2 * P[i + 1] + P[i + AW + 1]) - (P[i - AW - 1] + 2 * P[i - 1] + P[i + AW - 1])
    gy = (P[i + AW - 1] + 2 * P[i + AW] + P[i + AW + 1]) - (P[i - AW - 1] + 2 * P[i - AW] + P[i - AW + 1])
    mag = sqrt(gx * gx + gy * gy)
    GX[i] = gx; GY[i] = gy; M[i] = mag
    b = int(mag / 24); if (b > 63) b = 63; hist[b]++; tot++
  }
  # threshold: strong edges = the top ~6 % but never below 90
  acc_t = 0; T = 90
  for (b = 63; b >= 0; b--) { acc_t += hist[b]; if (acc_t > tot * 0.06) { T = b * 24; break } }
  if (T < 90) T = 90
  DET_T = T
  # non-maximum suppression along the gradient + Hough votes
  delete ACC; delete POL; ne = 0
  for (y = 1; y < AH - 1; y++) for (x = 1; x < AW - 1; x++) {
    i = y * AW + x; mag = M[i]
    if (mag < T) continue
    gx = GX[i]; gy = GY[i]
    # neighbours along the gradient
    nx_ = (abs_(gx) > 0.4142 * abs_(gy) ? (gx > 0 ? 1 : -1) : 0); ny_ = (abs_(gy) > 0.4142 * abs_(gx) ? (gy > 0 ? 1 : -1) : 0)
    if (M[i + ny_ * AW + nx_] > mag || M[i - ny_ * AW - nx_] >= mag) continue
    EDGE[i] = 1; ne++
    ang = atan2(gy, gx)                      # -pi..pi
    th = ang; s = 1
    if (th < 0) { th += pi_(); s = -1 }      # normal angle 0..pi ; s = polarity (gradient points along +n or -n)
    if (th >= pi_()) th -= pi_()
    for (dth = -2; dth <= 2; dth++) {
      d = int(th * 180 / pi_() + 0.5) + dth
      a1 = d; if (a1 < 0) a1 += 180; if (a1 >= 180) a1 -= 180
      a2 = a1 * pi_() / 180
      rho = (x + 0.5) * cos(a2) + (y + 0.5) * sin(a2)
      key = a1 * 2000 + int(rho + 1000 + 0.5)
      ACC[key] += mag * (1 - 0.18 * abs_(dth)); POL[key] += s * mag * (d < 0 || d >= 180 ? -1 : 1)
    }
  }
  # peaks: repeatedly the strongest cell, then clear its neighbourhood
  nl = 0; minv = AW * T * 0.10
  while (nl < 14) {
    best = 0; bk = -1
    for (k in ACC) if (ACC[k] > best) { best = ACC[k]; bk = k }
    if (bk < 0 || best < minv) break
    a1 = int(bk / 2000); r1 = bk - a1 * 2000
    # centroid of the 5x5 neighbourhood
    sw = 0; sa = 0; sr = 0; sp = 0
    for (da = -3; da <= 3; da++) for (dr = -3; dr <= 3; dr++) {
      aa = a1 + da; rr = r1 + dr; wrap = 0
      if (aa < 0) { aa += 180; wrap = 1 } else if (aa >= 180) { aa -= 180; wrap = 1 }
      rk = (wrap ? (2000 - rr) : rr)               # rho flips sign when theta wraps: 1000-offset
      key = aa * 2000 + (wrap ? (2000 - rr) : rr)
      v = ACC[key]
      if (v > 0) { sw += v; sa += da * v; sr += dr * v; sp += (wrap ? -POL[key] : POL[key]); delete ACC[key]; delete POL[key] }
    }
    LA[nl] = (a1 + sa / sw) * pi_() / 180; LR[nl] = (r1 + sr / sw) - 1000; LV[nl] = sw; LP[nl] = (sp >= 0 ? 1 : -1)
    nl++
  }
  NL = nl
  if (DEBUG) { printf "DBG T=%d edges=%d lines=%d\n", T, ne, nl > "/dev/stderr"; for (i = 0; i < nl; i++) printf "DBG line %d: angle=%.1fdeg rho=%.1f votes=%.0f pol=%d\n", i, LA[i] * 180 / pi_(), LR[i], LV[i], LP[i] > "/dev/stderr" }
  # candidate quads
  bestS = -1; NQ = 0
  for (a = 0; a < nl; a++) for (b = a + 1; b < nl; b++) {
    if (!opp(a, b)) continue
    for (c = a + 1; c < nl; c++) for (d = c + 1; d < nl; d++) {
      if (c == b || d == b) continue
      if (!opp(c, d)) continue
      quad_try(a, b, c, d)
    }
  }
  # the best three that are really different (bounding boxes overlapping less than 70 %)
  NSEL = 0
  while (NSEL < 3) {
    bi = -1; bsc = -1
    for (i = 0; i < NQ; i++) if (CS_[i] > bsc && !(i in USED)) { bsc = CS_[i]; bi = i }
    if (bi < 0) break
    USED[bi] = 1
    ok = 1
    for (j = 0; j < NSEL && ok; j++) if (bbox_iou(bi, SEL[j]) > 0.93) ok = 0
    if (ok) SEL[NSEL++] = bi
  }
  return bestS
}
function bbox_iou(a, b,    ax0, ax1, ay0, ay1, bx0, bx1, by0, by1, k, ix, iy, ia, un) {
  ax0 = 1e9; ax1 = -1e9; ay0 = 1e9; ay1 = -1e9; bx0 = 1e9; bx1 = -1e9; by0 = 1e9; by1 = -1e9
  for (k = 0; k < 4; k++) {
    x = CQ_[a, 2 * k]; y = CQ_[a, 2 * k + 1]; if (x < ax0) ax0 = x; if (x > ax1) ax1 = x; if (y < ay0) ay0 = y; if (y > ay1) ay1 = y
    x = CQ_[b, 2 * k]; y = CQ_[b, 2 * k + 1]; if (x < bx0) bx0 = x; if (x > bx1) bx1 = x; if (y < by0) by0 = y; if (y > by1) by1 = y
  }
  ix = (ax1 < bx1 ? ax1 : bx1) - (ax0 > bx0 ? ax0 : bx0); iy = (ay1 < by1 ? ay1 : by1) - (ay0 > by0 ? ay0 : by0)
  if (ix <= 0 || iy <= 0) return 0
  ia = ix * iy; un = (ax1 - ax0) * (ay1 - ay0) + (bx1 - bx0) * (by1 - by0) - ia
  return ia / un
}
function angdiff(t1, t2,    d) { d = t1 - t2; while (d > pi_() / 2) d -= pi_(); while (d < -pi_() / 2) d += pi_(); return abs_(d) }
function meanang(i, j,    s2, c2) { s2 = sin(2 * LA[i]) + sin(2 * LA[j]); c2 = cos(2 * LA[i]) + cos(2 * LA[j]); return 0.5 * atan2(s2, c2) }
function opp(i, j,    fl, rj, pj, dist) {            # two lines that can be opposite sides: roughly parallel, apart, opposite polarity
  if (angdiff(LA[i], LA[j]) > 0.52) return 0                   # within 30 degrees
  fl = (cos(LA[i]) * cos(LA[j]) + sin(LA[i]) * sin(LA[j]) < 0)    # the second normal points the other way: flip it
  rj = (fl ? -LR[j] : LR[j]); pj = (fl ? -LP[j] : LP[j])
  dist = abs_(LR[i] - rj)
  if (dist < 0.14 * (AW < AH ? AW : AH)) return 0
  if (pj == LP[i]) return 0                                    # an object's two opposite sides have opposite gradient directions
  return 1
}
function quad_try(a, b, c, d,    i, ord, k, px, py, ok, cx, cy, tmp, sup, s, mn, sm, area, n, score, pa, pb) {
  # pairs (a,b) and (c,d) must be about perpendicular to each other
  pa = meanang(a, b); pb = meanang(c, d)
  if (angdiff(pa, pb) < 0.9 || angdiff(pa, pb) > 1.75) {
    # not near 90 degrees (tolerance about 50..100)
    return
  }
  # corners as intersections
  L[0] = a; L[1] = c; L[2] = b; L[3] = d          # cyclic order of sides: a, c, b, d
  for (k = 0; k < 4; k++) {
    i = L[k]; j = L[(k + 1) % 4]
    if (!inter(cos(LA[i]), sin(LA[i]), LR[i], cos(LA[j]), sin(LA[j]), LR[j])) return
    CXs[k] = IX; CYs[k] = IY
  }
  # corners must lie in / near the picture
  for (k = 0; k < 4; k++) if (CXs[k] < -0.12 * AW || CXs[k] > 1.12 * AW || CYs[k] < -0.12 * AH || CYs[k] > 1.12 * AH) return
  # order clockwise from top-left (by angle around the centre)
  cx = (CXs[0] + CXs[1] + CXs[2] + CXs[3]) / 4; cy = (CYs[0] + CYs[1] + CYs[2] + CYs[3]) / 4
  for (k = 0; k < 4; k++) { OA[k] = atan2(CYs[k] - cy, CXs[k] - cx); OI[k] = k }
  for (i = 1; i < 4; i++) { tmp = OI[i]; k = i - 1; while (k >= 0 && OA[OI[k]] > OA[tmp]) { OI[k + 1] = OI[k]; k-- } OI[k + 1] = tmp }
  for (k = 0; k < 4; k++) { QX[k] = CXs[OI[k]]; QY[k] = CYs[OI[k]] }
  # convex + size
  area = 0; for (k = 0; k < 4; k++) { j = (k + 1) % 4; area += QX[k] * QY[j] - QX[j] * QY[k] }
  area = area / 2; if (area < 0.06 * AW * AH || area > 1.2 * AW * AH) return
  for (k = 0; k < 4; k++) {
    j = (k + 1) % 4; l = (k + 2) % 4
    cr = (QX[j] - QX[k]) * (QY[l] - QY[j]) - (QY[j] - QY[k]) * (QX[l] - QX[j])
    if (cr <= 0) return
  }
  for (k = 0; k < 4; k++) { j = (k + 1) % 4; sl = sqrt((QX[j] - QX[k]) ^ 2 + (QY[j] - QY[k]) ^ 2); if (sl < 0.18 * (AW < AH ? AW : AH)) return }
  # support of every side by edge pixels with the right direction and ONE polarity for all four
  mn = 1; sm = 0; pol_sum = 0; polc = 0
  for (k = 0; k < 4; k++) {
    j = (k + 1) % 4
    dx = QX[j] - QX[k]; dy = QY[j] - QY[k]; sl = sqrt(dx * dx + dy * dy); ox = dy / sl; oy = -dx / sl     # outward normal (clockwise, y down)
    n = int(sl / 2); if (n < 8) n = 8; sup = 0; cnt = 0; pp = 0
    for (s = 0; s < n; s++) {
      u = 0.06 + 0.88 * s / (n - 1); x = QX[k] + dx * u; y = QY[k] + dy * u
      found = 0
      for (oo = -2; oo <= 2 && !found; oo++) {
        xi = int(x + ox * oo); yi = int(y + oy * oo)
        if (xi < 1 || yi < 1 || xi >= AW - 1 || yi >= AH - 1) continue
        ii = yi * AW + xi
        if (EDGE[ii]) {
          g = sqrt(GX[ii] ^ 2 + GY[ii] ^ 2); cs = (GX[ii] * ox + GY[ii] * oy) / g
          if (abs_(cs) > 0.88) { found = 1; pp += (cs > 0 ? 1 : -1) }
        }
      }
      sup += found
    }
    sup = sup / n; SUP[k] = sup; if (sup < mn) mn = sup; sm += sup; pol_sum += (pp >= 0 ? 1 : -1) * 1; PS[k] = pp
  }
  # one polarity: all four sides outside brighter (+) or all darker (-)
  pos = 0; neg = 0; for (k = 0; k < 4; k++) { if (PS[k] > 0) pos++; else if (PS[k] < 0) neg++ }
  if (pos > 0 && neg > 0) return
  score = (sm / 4) * sqrt(mn) * (area / (AW * AH)) ^ 0.2
  if (mn < 0.35) return
  nq = NQ++
  CS_[nq] = score; CMN_[nq] = mn; CSM_[nq] = sm / 4
  for (k = 0; k < 4; k++) { CQ_[nq, 2 * k] = QX[k]; CQ_[nq, 2 * k + 1] = QY[k]; CP_[nq, k] = (PS[k] >= 0 ? 1 : -1) }
  if (score > bestS) bestS = score
}
# ------------------------------------------------------------------ follow the edges
# one pass over the four sides starting from the corners C[0..7]; returns number of good sides, new corners in NC[0..7]
function follow(band, step,    k, j, dx, dy, sl, ox, oy, n, s, u, x, y, o, bo, bv, v, r0, r1, r2, np, px, py, wsum, mx, my, sxx, sxy, syy, th, nxl, nyl, cl, i2, res, sig, good, w, tuk, it, lnx, lny, lc) {
  good = 0
  for (k = 0; k < 4; k++) {
    j = (k + 1) % 4
    dx = C[2 * j] - C[2 * k]; dy = C[2 * j + 1] - C[2 * k + 1]; sl = sqrt(dx * dx + dy * dy)
    if (sl < 6) { VALID[k] = 0; continue }
    ox = dy / sl; oy = -dx / sl
    n = int(sl / step); if (n < 10) n = 10; if (n > 60) n = 60
    np = 0
    for (s = 0; s < n; s++) {
      u = 0.08 + 0.84 * s / (n - 1); x = C[2 * k] + dx * u; y = C[2 * k + 1] + dy * u
      bv = -1; bo = 0
      for (o = -band; o <= band; o += 1) {
        v = SIGN[k] * (img(x + ox * (o + 0.5), y + oy * (o + 0.5)) - img(x + ox * (o - 0.5), y + oy * (o - 0.5)))
        v = v / (1 + (o / (band * 0.9 + 1)) ^ 2)
        R[o + 50] = v
        if (v > bv) { bv = v; bo = o }
      }
      if (bv < RMIN[k]) continue
      # sub-pixel: parabola through the neighbours
      r0 = R[bo - 1 + 50]; r1 = R[bo + 50]; r2 = R[bo + 1 + 50]
      if (bo > -band && bo < band) { den = r0 - 2 * r1 + r2; sbp = (den < -1e-9) ? 0.5 * (r0 - r2) / den : 0 } else sbp = 0
      if (sbp > 0.5) sbp = 0.5; if (sbp < -0.5) sbp = -0.5
      np++; PX[np] = x + ox * (bo + sbp); PY[np] = y + oy * (bo + sbp); PW_[np] = bv
    }
    if (np < n * 0.45) { VALID[k] = 0; continue }
    # robust line through the points (weights: edge strength x Tukey)
    for (i2 = 1; i2 <= np; i2++) WT[i2] = PW_[i2]
    for (it = 0; it < 3; it++) {
      wsum = 0; mx = 0; my = 0
      for (i2 = 1; i2 <= np; i2++) { wsum += WT[i2]; mx += WT[i2] * PX[i2]; my += WT[i2] * PY[i2] }
      if (wsum <= 0) break
      mx /= wsum; my /= wsum; sxx = 0; sxy = 0; syy = 0
      for (i2 = 1; i2 <= np; i2++) { sxx += WT[i2] * (PX[i2] - mx) ^ 2; sxy += WT[i2] * (PX[i2] - mx) * (PY[i2] - my); syy += WT[i2] * (PY[i2] - my) ^ 2 }
      th = 0.5 * atan2(2 * sxy, sxx - syy)            # direction angle of the line
      lnx = -sin(th); lny = cos(th)                     # unit normal
      if (lnx * ox + lny * oy < 0) { lnx = -lnx; lny = -lny }
      lc = lnx * mx + lny * my
      # residuals
      res = 0; cl = 0
      for (i2 = 1; i2 <= np; i2++) { RSD[i2] = lnx * PX[i2] + lny * PY[i2] - lc; res += abs_(RSD[i2]); cl++ }
      sig = 1.25 * res / cl; if (sig < 0.12) sig = 0.12
      for (i2 = 1; i2 <= np; i2++) { tuk = 1 - (RSD[i2] / (2.8 * sig)) ^ 2; WT[i2] = (tuk > 0 ? tuk * tuk : 0) * PW_[i2] }
    }
    LNX[k] = lnx; LNY[k] = lny; LC[k] = lc; VALID[k] = 1; good++
    # typical response (for the weak-sample threshold)
    wsum = 0; for (i2 = 1; i2 <= np; i2++) wsum += PW_[i2]
    RAVG[k] = wsum / np
    FSIG[k] = sig
  }
  return good
}
function corners_from_lines(    k, j, nv, mox, moy, mnx, mny, sa, sb, sd, dx, dy, ex, ey) {
  nv = 0
  for (k = 0; k < 4; k++) {
    j = (k + 3) % 4          # corner k is the meeting of side j (ending at k) and side k (starting at k)
    CV[k] = 0
    if (!VALID[j] || !VALID[k]) continue
    if (!inter(LNX[j], LNY[j], LC[j], LNX[k], LNY[k], LC[k])) continue
    NC[2 * k] = IX; NC[2 * k + 1] = IY; CV[k] = 1; nv++
  }
  if (nv == 4) return
  if (nv == 0) { for (k = 0; k < 8; k++) NC[k] = C[k]; return }
  # corners that could not be measured (a side with too little contrast): move them like the measured ones
  # (translation + turn + scale fitted on the measured corners, applied to where the others were)
  mox = 0; moy = 0; mnx = 0; mny = 0
  for (k = 0; k < 4; k++) if (CV[k]) { mox += OQ[2 * k]; moy += OQ[2 * k + 1]; mnx += NC[2 * k]; mny += NC[2 * k + 1] }
  mox /= nv; moy /= nv; mnx /= nv; mny /= nv
  sa = 1; sb = 0
  if (nv >= 2) {
    ex = 0; ey = 0
    for (k = 0; k < 4; k++) if (CV[k]) {
      dx = OQ[2 * k] - mox; dy = OQ[2 * k + 1] - moy
      ex += dx * (NC[2 * k] - mnx) + dy * (NC[2 * k + 1] - mny); ey += dx * (NC[2 * k + 1] - mny) - dy * (NC[2 * k] - mnx)
      sd += dx * dx + dy * dy
    }
    if (sd > 1e-6) { sa = ex / sd; sb = ey / sd }
    if (sa < 0.8 || sa > 1.25 || sb > 0.35 || sb < -0.35) { sa = 1; sb = 0 }
  }
  for (k = 0; k < 4; k++) if (!CV[k]) {
    dx = OQ[2 * k] - mox; dy = OQ[2 * k + 1] - moy
    NC[2 * k] = mnx + sa * dx - sb * dy; NC[2 * k + 1] = mny + sb * dx + sa * dy
  }
}
function setup_sides(    k, j, dx, dy, sl, ox, oy, x, y, s, v, sum, n) {
  # polarity of every side from the first picture: is it brighter outside (+1) or inside (-1)?
  for (k = 0; k < 4; k++) {
    j = (k + 1) % 4; dx = C[2 * j] - C[2 * k]; dy = C[2 * j + 1] - C[2 * k + 1]; sl = sqrt(dx * dx + dy * dy); ox = dy / sl; oy = -dx / sl
    sum = 0; n = 0
    for (s = 0; s < 24; s++) {
      u = 0.1 + 0.8 * s / 23; x = C[2 * k] + dx * u; y = C[2 * k + 1] + dy * u
      bv = 0; bw = 0
      for (o = -3; o <= 3; o++) { v = img(x + ox * (o + 0.5), y + oy * (o + 0.5)) - img(x + ox * (o - 0.5), y + oy * (o - 0.5)); w = abs_(v) / (1 + 0.6 * abs_(o)); if (w > bw) { bw = w; bv = v } }
      sum += (bv > 0 ? bw : -bw); n++
    }
    SIGN[k] = (sum >= 0 ? 1 : -1); RMIN[k] = 3.5; if (USEPS) SIGN[k] = BPS[k]
  }
}
function track_picture(    pass, k, good, b, moved, sx, sy, dmax, st) {
  # three passes: wide, then narrow (more accurate)
  for (k = 0; k < 8; k++) { C[k] = Q[k] + VEL * (Q[k] - PQ[k]); OQ[k] = Q[k] }      # start where the frame is going (it shakes, it does not jump)
  for (pass = 0; pass < 3; pass++) {
    b = (pass == 0 ? BAND : (pass == 1 ? 3 : 2)); st = (pass == 0 ? 4 : 2.5)
    good = follow(b, st)
    corners_from_lines()
    # sanity: a corner may not jump further than the band allows (+ a margin)
    dmax = 0
    for (k = 0; k < 4; k++) { sx = NC[2 * k] - C[2 * k]; sy = NC[2 * k + 1] - C[2 * k + 1]; d = sqrt(sx * sx + sy * sy); if (d > dmax) dmax = d }
    if (dmax > BAND * 1.8 + 4) { CONF = 0; return }
    for (k = 0; k < 8; k++) C[k] = NC[k]
  }
  CONF = good / 4
  # keep the weak-sample level for each side
  for (k = 0; k < 4; k++) if (VALID[k]) RMIN[k] = (0.25 * RAVG[k] > 3.5 ? 0.25 * RAVG[k] : 3.5)
  for (k = 0; k < 8; k++) { PQ[k] = OQ[k]; Q[k] = C[k] }
}
BEGIN { if (AW == "" || AH == "") exit 2; if (BAND == "") BAND = 10; if (VEL == "") VEL = 0.5; if (MODE == "") MODE = "track"; nrow = 0; fr = 0; NR_ = 0 }
{
  base = nrow * AW
  for (x = 0; x < AW; x++) P[base + x] = $(x + 1) + 0
  nrow++
  if (nrow < AH) next
  nrow = 0
  if (fr == 0) {
    if (SEED != "") { split(SEED, sd, " "); for (k = 0; k < 8; k++) Q[k] = sd[k + 1] + 0; DSCORE = 1 }
    else {
      sc = detect()
      if (sc < 0 || NSEL == 0) { print "Q none"; exit 3 }
      for (i = 0; i < NSEL; i++) {
        c = SEL[i]
        printf "Q %d %.3f %.3f %.3f %.3f %.3f %.3f %.3f %.3f score %.3f support-min %.2f support-mean %.2f\n", i + 1, CQ_[c, 0], CQ_[c, 1], CQ_[c, 2], CQ_[c, 3], CQ_[c, 4], CQ_[c, 5], CQ_[c, 6], CQ_[c, 7], CS_[c], CMN_[c], CSM_[c]
      }
      if (MODE == "detect") exit 0
      pk = (PICK == "" ? 1 : PICK + 0) - 1; if (pk < 0 || pk >= NSEL) pk = 0
      c = SEL[pk]
      for (k = 0; k < 8; k++) Q[k] = CQ_[c, k]
      for (k = 0; k < 4; k++) BPS[k] = CP_[c, k]
      USEPS = 1
    }
    for (k = 0; k < 8; k++) C[k] = Q[k]
    setup_sides()
    for (k = 0; k < 8; k++) { Q[k] = C[k]; PQ[k] = C[k] }
  }
  track_picture()
  printf "T %d %.3f %.3f %.3f %.3f %.3f %.3f %.3f %.3f %.2f\n", fr, Q[0], Q[1], Q[2], Q[3], Q[4], Q[5], Q[6], Q[7], CONF
  fr++
}
FS_AWK_TRACK_EOF
  cat > "$1/fs_paths.awk" <<'FS_AWK_PATHS_EOF'
# fs_paths.awk - from the tracked corners to an ffmpeg filter graph.
#   input : "T n x0 y0 x1 y1 x2 y2 x3 y3 conf" lines (analysis pixels, corners TL TR BR BL)
#   -v SX= -v SY=       analysis -> picture scale
#   -v W= -v H= -v FPS=  picture size and frame rate
#   -v MODE=inplace|crop|lock|isolate   -v BG=black|alpha   -v SMOOTH=seconds (0 = hold still)
#   -v INSET=percent    -v OUTW= -v OUTH=   (crop; 0 = from the frame itself)   -v ASPECT=a:b (crop; "" = measured)
#   -v INFO=file        writes the numbers the caller wants to show
function abs_(v) { return v < 0 ? -v : v }
function homog(S, D,    i, r, c, A, p, f, tmp, m, x, y, u, v) {
  for (i = 0; i < 4; i++) {
    x = S[2 * i]; y = S[2 * i + 1]; u = D[2 * i]; v = D[2 * i + 1]
    r = 2 * i
    A[r, 0] = x; A[r, 1] = y; A[r, 2] = 1; A[r, 3] = 0; A[r, 4] = 0; A[r, 5] = 0; A[r, 6] = -u * x; A[r, 7] = -u * y; A[r, 8] = u
    r = 2 * i + 1
    A[r, 0] = 0; A[r, 1] = 0; A[r, 2] = 0; A[r, 3] = x; A[r, 4] = y; A[r, 5] = 1; A[r, 6] = -v * x; A[r, 7] = -v * y; A[r, 8] = v
  }
  for (c = 0; c < 8; c++) {
    p = c; for (r = c + 1; r < 8; r++) if (abs_(A[r, c]) > abs_(A[p, c])) p = r
    if (abs_(A[p, c]) < 1e-12) return 0
    if (p != c) for (m = 0; m < 9; m++) { tmp = A[c, m]; A[c, m] = A[p, m]; A[p, m] = tmp }
    for (r = 0; r < 8; r++) if (r != c) { f = A[r, c] / A[c, c]; if (f != 0) for (m = c; m < 9; m++) A[r, m] -= f * A[c, m] }
  }
  for (i = 0; i < 8; i++) HH[i] = A[i, 8] / A[i, i]
  HH[8] = 1
  return 1
}
function applyH(x, y,    w) { w = HH[6] * x + HH[7] * y + 1; AX = (HH[0] * x + HH[1] * y + HH[2]) / w; AY = (HH[3] * x + HH[4] * y + HH[5]) / w }
function med5(a, b, c, d, e,    t, i, j, arr) {
  arr[0] = a; arr[1] = b; arr[2] = c; arr[3] = d; arr[4] = e
  for (i = 1; i < 5; i++) { t = arr[i]; j = i - 1; while (j >= 0 && arr[j] > t) { arr[j + 1] = arr[j]; j-- } arr[j + 1] = t }
  return arr[2]
}
function tree(V, lo, hi,    mid) {         # balanced if(lte(in,K),..,..) tree; "in" counts from 1
  if (lo == hi) return sprintf("%.2f", V[lo])
  mid = int((lo + hi) / 2)
  return "if(lte(in," mid ")," tree(V, lo, mid) "," tree(V, mid + 1, hi) ")"
}
function persp(P, dynamic, sense,    k, s) {   # P[n,k] k=0..7 (TL TR BR BL) -> perspective filter text; the filter wants TL TR BL BR
  s = "perspective="
  if (dynamic) {
    for (k = 0; k < 4; k++) { }
    for (n = 1; n <= N; n++) { C0[n] = P[n, 0]; C1[n] = P[n, 1]; C2[n] = P[n, 2]; C3[n] = P[n, 3]; C4[n] = P[n, 6]; C5[n] = P[n, 7]; C6[n] = P[n, 4]; C7[n] = P[n, 5] }
    s = s "x0='" tree(C0, 1, N) "':y0='" tree(C1, 1, N) "':x1='" tree(C2, 1, N) "':y1='" tree(C3, 1, N) "':x2='" tree(C4, 1, N) "':y2='" tree(C5, 1, N) "':x3='" tree(C6, 1, N) "':y3='" tree(C7, 1, N) "':eval=frame"
  } else {
    s = s sprintf("x0=%.3f:y0=%.3f:x1=%.3f:y1=%.3f:x2=%.3f:y2=%.3f:x3=%.3f:y3=%.3f", P[1, 0], P[1, 1], P[1, 2], P[1, 3], P[1, 6], P[1, 7], P[1, 4], P[1, 5])
  }
  return s ":sense=" sense ":interpolation=cubic"
}
function cross3(a1, a2, a3, b1, b2, b3) { CRX = a2 * b3 - a3 * b2; CRY = a3 * b1 - a1 * b3; CRZ = a1 * b2 - a2 * b1 }
function aspect_true(q,    u0, v0, m1x, m1y, m2x, m2y, m3x, m3y, m4x, m4y, k2, k3, c1x, c1y, c1z, c2x, c2y, c2z, d, f2, n21, n22, n23, n31, n32, n33, r2, den, num) {
  # the real width/height of a rectangle seen in perspective (Zhang & He 2007), principal point = picture centre. returns 0 when it cannot say.
  u0 = W / 2; v0 = H / 2
  m1x = q[0] - u0; m1y = q[1] - v0; m2x = q[2] - u0; m2y = q[3] - v0; m4x = q[4] - u0; m4y = q[5] - v0; m3x = q[6] - u0; m3y = q[7] - v0
  cross3(m1x, m1y, 1, m4x, m4y, 1); c1x = CRX; c1y = CRY; c1z = CRZ
  cross3(m2x, m2y, 1, m4x, m4y, 1); c2x = CRX; c2y = CRY; c2z = CRZ
  d = c2x * m3x + c2y * m3y + c2z
  if (abs_(d) < 1e-9) return 0
  k2 = (c1x * m3x + c1y * m3y + c1z) / d
  cross3(m3x, m3y, 1, m4x, m4y, 1)
  d = CRX * m2x + CRY * m2y + CRZ
  if (abs_(d) < 1e-9) return 0
  k3 = (c1x * m2x + c1y * m2y + c1z) / d
  n21 = k2 * m2x - m1x; n22 = k2 * m2y - m1y; n23 = k2 - 1
  n31 = k3 * m3x - m1x; n32 = k3 * m3y - m1y; n33 = k3 - 1
  if (abs_(n23 * n33) < 1e-6) return 0
  f2 = -(1 / (n23 * n33)) * ((n21 * n31 + n22 * n32) + 0)       # u0=v0=0 after centring
  if (f2 <= 0) return 0
  num = (n21 * n21 + n22 * n22) / f2 + n23 * n23
  den = (n31 * n31 + n32 * n32) / f2 + n33 * n33
  if (den <= 0 || num <= 0) return 0
  r2 = sqrt(num / den)
  if (r2 < 0.2 || r2 > 5) return 0
  return r2
}
BEGIN { N = 0 }
$1 == "T" { n = $2 + 1; if (n > N) N = n; for (k = 0; k < 8; k++) Q[n, k] = $(k + 3) * ((k % 2 == 0) ? SX : SY); CF[n] = $11 + 0 }
END {
  if (N < 2) { print "no frames" > "/dev/stderr"; exit 2 }
  # --- 1. spikes out, holes filled (lost pictures are those with confidence 0, or a single picture that sticks out of the motion of its neighbours:
  #        a shake bends smoothly, a lost edge makes one sharp corner; the bar follows how much the picture normally accelerates)
  for (n = 1; n <= N; n++) BAD[n] = (CF[n] <= 0)
  nd = 0
  for (k = 0; k < 8; k++) for (n = 2; n <= N - 1; n++) { D2[k, n] = Q[n - 1, k] - 2 * Q[n, k] + Q[n + 1, k]; v = D2[k, n] < 0 ? -D2[k, n] : D2[k, n]; ABS2[++nd] = v }
  for (i = 2; i <= nd; i++) { t = ABS2[i]; j = i - 1; while (j >= 1 && ABS2[j] > t) { ABS2[j + 1] = ABS2[j]; j-- } ABS2[j + 1] = t }
  med2 = (nd > 0 ? ABS2[int((nd + 1) / 2)] : 0)
  lim = 12 * med2; if (lim < 0.008 * W) lim = 0.008 * W
  for (k = 0; k < 8; k++) for (n = 3; n <= N - 2; n++) if (!BAD[n]) {
    v = abs_(D2[k, n])
    if (v > lim && v >= abs_(D2[k, n - 1]) && v >= abs_(D2[k, n + 1])) BAD[n] = 1
  }
  nbad = 0; for (n = 1; n <= N; n++) nbad += BAD[n]
  for (n = 1; n <= N; n++) if (BAD[n]) {
    lo = n - 1; while (lo >= 1 && BAD[lo]) lo--
    hi = n + 1; while (hi <= N && BAD[hi]) hi++
    for (k = 0; k < 8; k++) {
      if (lo < 1 && hi > N) v = Q[n, k]
      else if (lo < 1) v = Q[hi, k]
      else if (hi > N) v = Q[lo, k]
      else v = Q[lo, k] + (Q[hi, k] - Q[lo, k]) * (n - lo) / (hi - lo)
      Q[n, k] = v
    }
  }
  # --- 2. inset (a little inside the frame, to leave a bezel out): perspective-correct, through the unit square
  if (INSET + 0 > 0) {
    p = INSET / 100
    U[0] = 0; U[1] = 0; U[2] = 1; U[3] = 0; U[4] = 1; U[5] = 1; U[6] = 0; U[7] = 1
    for (n = 1; n <= N; n++) {
      for (k = 0; k < 8; k++) D[k] = Q[n, k]
      homog(U, D)
      applyH(p, p); Q[n, 0] = AX; Q[n, 1] = AY; applyH(1 - p, p); Q[n, 2] = AX; Q[n, 3] = AY
      applyH(1 - p, 1 - p); Q[n, 4] = AX; Q[n, 5] = AY; applyH(p, 1 - p); Q[n, 6] = AX; Q[n, 7] = AY
    }
  }
  # --- 3. where the frame should STAY: one fixed place (median), or its own slow path (inplace)
  for (k = 0; k < 8; k++) {
    for (n = 1; n <= N; n++) tmpv[n] = Q[n, k]
    for (i = 2; i <= N; i++) { t = tmpv[i]; j = i - 1; while (j >= 1 && tmpv[j] > t) { tmpv[j + 1] = tmpv[j]; j-- } tmpv[j + 1] = t }
    HOLD[k] = tmpv[int((N + 1) / 2)]
  }
  sig = SMOOTH * FPS
  if (MODE == "inplace" && sig > 0.3) {
    rad = int(3 * sig + 0.5); if (rad < 1) rad = 1
    wsum = 0; for (d = -rad; d <= rad; d++) { KW[d] = exp(-(d * d) / (2 * sig * sig)); wsum += KW[d] }
    for (k = 0; k < 8; k++) for (n = 1; n <= N; n++) {
      s = 0
      for (d = -rad; d <= rad; d++) { j = n + d; if (j < 1) j = 2 - j; if (j > N) j = 2 * N - j; if (j < 1) j = 1; s += KW[d] * Q[j, k] }
      T[n, k] = s / wsum
    }
  } else {
    for (n = 1; n <= N; n++) for (k = 0; k < 8; k++) T[n, k] = HOLD[k]
  }
  # --- 4. the picture corners after the warp  (sense=destination wants where the picture's own corners GO)
  IC[0] = 0; IC[1] = 0; IC[2] = W; IC[3] = 0; IC[4] = 0; IC[5] = H; IC[6] = W; IC[7] = H     # TL TR BL BR as pairs
  if (MODE != "crop") {
    for (n = 1; n <= N; n++) {
      for (k = 0; k < 8; k++) { S4[k] = Q[n, k]; D4[k] = T[n, k] }
      if (!homog(S4, D4)) { for (k = 0; k < 8; k++) WC[n, k] = (k % 2 == 0 ? (k == 2 || k == 6 ? W : 0) : (k >= 4 ? H : 0)); continue }
      applyH(0, 0); WC[n, 0] = AX; WC[n, 1] = AY            # TL
      applyH(W, 0); WC[n, 2] = AX; WC[n, 3] = AY            # TR
      applyH(W, H); WC[n, 4] = AX; WC[n, 5] = AY            # BR
      applyH(0, H); WC[n, 6] = AX; WC[n, 7] = AY            # BL
    }
  }
  # --- 5. size of the result (crop)
  hq0 = sqrt((HOLD[2] - HOLD[0]) ^ 2 + (HOLD[3] - HOLD[1]) ^ 2); hq1 = sqrt((HOLD[4] - HOLD[6]) ^ 2 + (HOLD[5] - HOLD[7]) ^ 2)
  vq0 = sqrt((HOLD[6] - HOLD[0]) ^ 2 + (HOLD[7] - HOLD[1]) ^ 2); vq1 = sqrt((HOLD[4] - HOLD[2]) ^ 2 + (HOLD[5] - HOLD[3]) ^ 2)
  ow = (hq0 + hq1) / 2; oh = (vq0 + vq1) / 2
  at = aspect_true(HOLD); ASP_EST = at
  if (ASPECT == "" && at > 0) { area = ow * oh; ow = sqrt(area * at); oh = ow / at }
  if (ASPECT != "") { split(ASPECT, ar, ":"); a = ar[1] / ar[2]; area = ow * oh; ow = sqrt(area * a); oh = ow / a }
  if (OUTW + 0 > 0 && OUTH + 0 > 0) { ow = OUTW; oh = OUTH }
  OW = int(ow / 2 + 0.5) * 2; OH = int(oh / 2 + 0.5) * 2; if (OW < 16) OW = 16; if (OH < 16) OH = 16
  # --- 6. the graph
  g = ""
  if (MODE == "crop") {
    # a window around everything the frame ever covers, with the shape of the result, so the warp works near 1:1
    x0 = 1e9; y0 = 1e9; x1 = -1e9; y1 = -1e9
    for (n = 1; n <= N; n++) for (k = 0; k < 4; k++) { x = Q[n, 2 * k]; y = Q[n, 2 * k + 1]; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y }
    x0 -= 3; y0 -= 3; x1 += 3; y1 += 3
    bw = x1 - x0; bh = y1 - y0; ar2 = OW / OH
    if (bw / bh < ar2) { nb = bh * ar2; x0 -= (nb - bw) / 2; bw = nb } else { nb = bw / ar2; y0 -= (nb - bh) / 2; bh = nb }
    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0
    if (x0 + bw > W) bw = W - x0; if (y0 + bh > H) bh = H - y0
    bx = int(x0 / 2) * 2; by = int(y0 / 2) * 2; cw = int(bw / 2) * 2; ch = int(bh / 2) * 2
    if (cw < 16 || ch < 16) { bx = 0; by = 0; cw = W; ch = H }
    for (n = 1; n <= N; n++) for (k = 0; k < 8; k++) PC[n, k] = Q[n, k] - ((k % 2 == 0) ? bx : by)
    g = "format=yuv420p,crop=" cw ":" ch ":" bx ":" by "," persp(PC, 1, "source") ",scale=" OW ":" OH ":flags=lanczos,setsar=1"
  } else if (MODE == "lock") {
    wp = persp(WC, 1, "destination")
    g = lockgraph(wp, "")
  } else if (MODE == "isolate") {
    wp = persp(WC, 1, "destination")
    for (k = 0; k < 8; k++) HP[1, k] = HOLD[k]
    g = lockgraph(wp, persp(HP, 0, "destination"))
  } else {   # inplace: the picture around the frame is warped along with it; a feathered polygon (the frame plus a margin) decides where
    wp = persp(WC, 1, "destination")
    # margin around the frame = the most the frame ever moves from its place + room for the bezel, so the seam lies on the plain wall
    md = 0
    for (n = 1; n <= N; n++) for (k = 0; k < 4; k++) { dx = Q[n, 2 * k] - T[n, 2 * k]; dy = Q[n, 2 * k + 1] - T[n, 2 * k + 1]; d = sqrt(dx * dx + dy * dy); if (d > md) md = d }
    if (MARGIN == "") { mgx = (md + 0.07 * (ow < oh ? ow : oh)) / ow; mgy = (md + 0.07 * (ow < oh ? ow : oh)) / oh } else { mgx = MARGIN / 100; mgy = MARGIN / 100 }
    if (mgx > 0.9) mgx = 0.9; if (mgy > 0.9) mgy = 0.9
    U[0] = 0; U[1] = 0; U[2] = 1; U[3] = 0; U[4] = 1; U[5] = 1; U[6] = 0; U[7] = 1
    for (n = 1; n <= N; n++) {
      for (k = 0; k < 8; k++) D[k] = T[n, k]
      homog(U, D)
      applyH(-mgx, -mgy); SP[n, 0] = AX; SP[n, 1] = AY; applyH(1 + mgx, -mgy); SP[n, 2] = AX; SP[n, 3] = AY
      applyH(1 + mgx, 1 + mgy); SP[n, 4] = AX; SP[n, 5] = AY; applyH(-mgx, 1 + mgy); SP[n, 6] = AX; SP[n, 7] = AY
    }
    mp = persp(SP, 1, "destination")
    fe = 0.004 * W; if (fe < 2) fe = 2
    g = "format=yuv420p,split=3[o][w][b];[w]" wp "[wv];[b]" maskhead() "," mp maskfix() sprintf(",gblur=sigma=%.1f", fe) "[m];[wv][m]alphamerge[wa];[o][wa]overlay=format=yuv420"
  }
  print g
  printf "frames %d  spikes/holes %d  out %dx%d  aspect-estimate %.3f  hold-quad %.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f\n", N, nbad, OW, OH, ASP_EST, HOLD[0], HOLD[1], HOLD[2], HOLD[3], HOLD[4], HOLD[5], HOLD[6], HOLD[7] > INFO
}
function maskhead() { return "lutyuv=y=255:u=128:v=128,format=gray,drawbox=x=0:y=0:w=iw:h=ih:color=black:t=1" }
function maskfix() { return ",lutyuv=y='clip((val-16)*1.0669,0,255)'" }
function lockgraph(wp, polyp,    s) {
  # exposure mask: the picture's own outline (white inside, black where the warp shows nothing)
  if (BG == "alpha") {
    if (polyp == "") s = "format=yuva420p,split=2[a][b];[a]" wp "[v];[b]" maskhead() "," wp maskfix() "[m];[v][m]alphamerge"
    else s = "format=yuva420p,split=3[a][b][c];[a]" wp "[v];[b]" maskhead() "," wp maskfix() "[m];[c]" maskhead() "," polyp maskfix() "[p];[m][p]blend=all_mode=multiply[mm];[v][mm]alphamerge"
  } else {
    if (polyp == "") s = "format=yuv420p,split=3[a][b][c];[a]" wp "[v];[b]" maskhead() "," wp maskfix() "[m];[c]lutyuv=y=16:u=128:v=128[k];[v][m]alphamerge[va];[k][va]overlay=format=yuv420"
    else s = "format=yuv420p,split=4[a][b][c][d];[a]" wp "[v];[b]" maskhead() "," wp maskfix() "[m];[c]" maskhead() "," polyp maskfix() "[p];[m][p]blend=all_mode=multiply[mm];[d]lutyuv=y=16:u=128:v=128[k];[v][mm]alphamerge[va];[k][va]overlay=format=yuv420"
  }
  return s
}
FS_AWK_PATHS_EOF
}
fs_caps() {   # the filters the modes need
  local f need="perspective"
  case $FS_MODE in
    global) return 0;;
    crop) need="perspective scale";;
    *) need="perspective maskedmerge lutyuv blend gblur alphamerge";;
  esac
  for f in $need; do have_filter "$f" || { err "This ffmpeg has no '$f' filter - the frame stabilizer cannot run here."; return 1; }; done
  return 0
}
fs_aw() {   # -> FS_AW FS_AH FS_BAND : the size the tracker works at (LG_FW / LG_FH must be set)
  local aw
  case $FS_DETAIL in low) aw=256;; high) aw=448;; *) aw=320;; esac
  (( aw > LG_FW )) && aw=$(( LG_FW / 2 * 2 ))
  FS_AW=$aw; FS_AH=$(( (aw * LG_FH / LG_FW + 1) / 2 * 2 ))
  FS_BAND=$(( aw / 32 )); (( FS_BAND < 8 )) && FS_BAND=8
}
fs_frames() {   # $1 src [extra output args] -> small gray pictures (raw) on stdout; the same frames (and count) the encoder will see
  local src=$1; shift
  # setpts: phone videos often have a variable frame rate with repeated / crowded time stamps; the rawvideo muxer of a newer ffmpeg then stops with
  # "Application provided invalid, non monotonically increasing dts". Every picture gets a clean, evenly spaced time stamp here (only their ORDER matters).
  ffmpeg -nostdin -v error "${IN_OPTS[@]}" -i "$src" -map 0:v:0 -an -sn -dn -vf "scale=${FS_AW}:${FS_AH}:flags=area,format=gray,setpts=N/(30*TB)" \
    "${FPSMODE_OPT[@]}" "${ENCTB_OPT[@]}" "$@" -f rawvideo -pix_fmt gray - 2>>"$LOG"
}
fs_detect() { spin_start "finding frame"; fs_detect_run "$@"; local rc=$?; spin_stop; return $rc; }
fs_detect_run() {   # $1 src -> FS_QC[1..FS_NQ] (corners TL TR BR BL, tracker pixels) and FS_QS[] (scores) ; rc 0 = something found
  local out line
  FS_QC=(); FS_QS=(); FS_NQ=0
  out=$(fs_frames "$1" -frames:v 1 | od -An -v -tu1 -w"$FS_AW" | awk -v AW="$FS_AW" -v AH="$FS_AH" -v MODE=detect -f "$FSD/fs_track.awk" 2>>"$LOG")
  while read -r line; do
    [[ $line == "Q "[0-9]* ]] || continue
    FS_NQ=$(( FS_NQ + 1 ))
    FS_QC[FS_NQ]=$(awk '{ printf "%s %s %s %s %s %s %s %s", $3, $4, $5, $6, $7, $8, $9, $10 }' <<<"$line")
    FS_QS[FS_NQ]=$(awk '{ for (i = 1; i <= NF; i++) if ($i == "score") print $(i + 1) }' <<<"$line")
  done <<<"$out"
  (( FS_NQ > 0 ))
}
fs_parse_corners() {   # $1 "x,y x,y x,y x,y" (pixels of the picture, or with %) -> FS_MQ in tracker pixels, ordered TL TR BR BL ; rc 0 ok
  local t=${1//[,;]/ }
  FS_MQ=$(awk -v t="$t" -v FW="$LG_FW" -v FH="$LG_FH" -v AW="$FS_AW" -v AH="$FS_AH" 'BEGIN{
    n = split(t, a, " "); if (n != 8) exit 1
    for (i = 1; i <= 8; i++) {
      v = a[i]; pc = (v ~ /%$/); sub(/%$/, "", v); if (v !~ /^-?[0-9.]+$/) exit 1; v += 0
      if (pc) v = v / 100 * ((i % 2) ? FW : FH)
      p[i] = v * ((i % 2) ? AW / FW : AH / FH) }
    for (k = 0; k < 4; k++) { X[k] = p[2 * k + 1]; Y[k] = p[2 * k + 2] }
    cx = (X[0] + X[1] + X[2] + X[3]) / 4; cy = (Y[0] + Y[1] + Y[2] + Y[3]) / 4
    for (k = 0; k < 4; k++) { A[k] = atan2(Y[k] - cy, X[k] - cx); I[k] = k }
    for (i = 1; i < 4; i++) { t2 = I[i]; j = i - 1; while (j >= 0 && A[I[j]] > A[t2]) { I[j + 1] = I[j]; j-- } I[j + 1] = t2 }
    for (k = 0; k < 4; k++) printf "%s%.3f %.3f", (k ? " " : ""), X[I[k]], Y[I[k]]
  }') && [[ -n $FS_MQ ]]
}
fs_outline_pgm() {   # $1 corners (tracker pixels) $2 out.pgm : the outline of the quad, one pixel thin
  awk -v Q="$1" -v AW="$FS_AW" -v AH="$FS_AH" 'BEGIN{
    split(Q, q, " "); for (i = 0; i < AW * AH; i++) M[i] = 0
    for (k = 0; k < 4; k++) {
      j = (k + 1) % 4; x0 = q[2 * k + 1]; y0 = q[2 * k + 2]; x1 = q[2 * j + 1]; y1 = q[2 * j + 2]
      n = int(sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) * 2) + 2
      for (s = 0; s <= n; s++) { x = x0 + (x1 - x0) * s / n; y = y0 + (y1 - y0) * s / n; xi = int(x); yi = int(y); if (x >= 0 && xi < AW && y >= 0 && yi < AH) M[yi * AW + xi] = 255 } }
    print "P2"; print AW, AH; print 255
    for (y = 0; y < AH; y++) { l = ""; for (x = 0; x < AW; x++) l = l M[y * AW + x] " "; print l } }' > "$2"
}
fs_make_preview() {   # $1 src $2 out.png : the first picture with the numbered outlines of the candidates (the picked one is drawn last)
  local src=$1 out=$2 i n cols=(red lime cyan) inputs=() fc="" last="0:v" th c x y
  [[ $src == /* ]] || src="$PWD/$src"; [[ $out == /* ]] || out="$PWD/$out"
  (( FS_NQ > 0 )) || return 1
  for (( i = 1; i <= FS_NQ && i <= 3; i++ )); do
    fs_outline_pgm "${FS_QC[i]}" "$FSD/o$i.pgm" || return 1
    inputs+=(-i "$FSD/o$i.pgm")
    fc+="[$i:v]scale=${LG_FW}:${LG_FH}:flags=neighbor,format=gray,dilation,dilation[a$i];color=c=${cols[i-1]}:s=${LG_FW}x${LG_FH}:r=1:d=1,format=rgba[c$i];[c$i][a$i]alphamerge[o$i];"
    fc+="[$last][o$i]overlay=eof_action=pass[b$i];"; last="b$i"
  done
  c=$(( LG_FH / 90 )); (( c < 3 )) && c=3
  fc+="[$last]null"
  for (( i = 1; i <= FS_NQ && i <= 3; i++ )); do
    read -r x y <<<"$(awk -v Q="${FS_QC[i]}" -v SX="$(( LG_FW ))" -v AW="$FS_AW" -v SY="$LG_FH" -v AH="$FS_AH" 'BEGIN{ split(Q, q, " "); printf "%d %d", q[1] * SX / AW, q[2] * SY / AH }')"
    y=$(( y - 8 * c )); (( y < 0 )) && y=$(( y + 16 * c )); x=$(( x + (i - 1) * 7 * c )); (( x < 0 )) && x=0
    fc+=$(logo_badge "$i" "$x" "$y" "$c")
  done
  fc+=",scale=-2:540[pv]"
  ffmpeg -nostdin -v error -y "${IN_OPTS[@]}" -i "$src" "${inputs[@]}" -filter_complex "$fc" -map "[pv]" -frames:v 1 "$out" 2>>"$LOG"
  [[ -s $out ]]
}
fs_track_run() {   # $1 src $2 out.txt [awk -v ...] : follows the frame in every picture, with a progress line. rc 0 ok
  local src=$1 out=$2 pid n t0=$SECONDS total
  shift 2
  total=$(awk -v d="$EDUR" -v f="$SRC_FPS" 'BEGIN{ printf "%d", d * f + 0.5 }'); (( total < 1 )) && total=1
  : > "$out"
  ( fs_frames "$src" | od -An -v -tu1 -w"$FS_AW" | awk -v AW="$FS_AW" -v AH="$FS_AH" -v BAND="$FS_BAND" "$@" -f "$FSD/fs_track.awk" > "$out" 2>>"$LOG" ) &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    n=$(wc -l < "$out" 2>/dev/null); n=${n:-0}
    if [[ -t 1 ]]; then
      local el=$(( SECONDS - t0 )) x
      ui_mmss "$el"; x=$UI_T; (( n > 0 )) && { ui_mmss $(( el * (total - n > 0 ? total - n : 0) / n )); x="left $UI_T · $x"; }
      ui_line "following" $(( n * 100 / total > 100 ? 100 : n * 100 / total )) "$x · $n/$total"
    fi
    sleep 0.25
  done
  wait "$pid"
  [[ -t 1 ]] && printf '\r\033[K'
  n=$(grep -c '^T ' "$out" 2>/dev/null); (( n >= 2 ))
}
fs_global() { spin_start "measuring shake"; fs_global_run "$@"; local rc=$?; spin_stop; return $rc; }
fs_global_run() {   # $1 src -> FS_GRAPH for the whole-picture mode
  local src=$1 sm
  sm=$(awk -v s="${FS_SMOOTH:-0.8}" -v f="$SRC_FPS" 'BEGIN{ v = int(s * f / 2 + 0.5); if (v < 3) v = 3; print v }')
  if have_filter vidstabdetect && have_filter vidstabtransform; then
    info "  Measuring the shake of the whole picture (vidstab) ..."
    ffmpeg -nostdin -v error -y "${IN_OPTS[@]}" -i "$src" -map 0:v:0 -an -sn -dn -vf "vidstabdetect=shakiness=7:accuracy=15:result=$FSD/stab.trf" "${FPSMODE_OPT[@]}" -f null - 2>>"$LOG" \
      || { err "  The shake analysis failed."; return 2; }
    [[ -s $FSD/stab.trf ]] || { err "  The shake analysis wrote nothing."; return 2; }
    FS_GRAPH="vidstabtransform=input=stab.trf:smoothing=$sm:optzoom=1:zoomspeed=0.25:interpol=bicubic,unsharp=5:5:0.6:3:3:0.3"; FS_TRF=1
  else
    warn "  This ffmpeg has no vidstab - using the simpler deshake filter."
    FS_GRAPH="deshake=rx=48:ry=48:edge=mirror"
  fi
  return 0
}
fs_prepare() {   # $1 src -> FS_GRAPH. rc 0 = go, 1 = nothing to do, 2 = error
  local src=$1 i ans pick=0 man dir base rc seed cnt lost weak mx
  FS_GRAPH=""; FS_TRF=0; FS_PICKED=0; FS_ALPHA=0
  fs_caps || return 2
  logo_dims "$src" || { err "Cannot read the picture size of: $(basename -- "$src")"; return 2; }
  FSD=$(mktemp -d) || { err "Cannot create temp dir."; return 2; }
  if [[ $FS_MODE == global ]]; then
    fs_global "$src"; rc=$?
    (( rc == 0 )) || { rm -rf -- "$FSD"; FSD=""; return 2; }
    return 0
  fi
  fs_awk_write "$FSD"
  fs_aw
  [[ $FS_MODE == lock || $FS_MODE == isolate ]] && [[ $FS_BG == alpha ]] && FS_ALPHA=1
  dir=${OUTDIR:-$(dirname -- "$src")}; base=$(basename -- "$src"); base=${base%.*}
  info "  Looking for the frame (screen / sheet / picture frame) in the first picture ..."
  if [[ -n $FS_CORNERS ]]; then
    fs_parse_corners "$FS_CORNERS" || { err "  --frame-corners needs 4 points: x,y x,y x,y x,y (pixels or %), for example \"20%,15% 80%,15% 80%,85% 20%,85%\""; rm -rf -- "$FSD"; FSD=""; return 2; }
    FS_NQ=1; FS_QC[1]=$FS_MQ; FS_QS[1]=1; FS_PICKED=1
  elif ! fs_detect "$src"; then
    warn "  No four-sided frame found in the first picture of $(basename -- "$src")."
    if (( FS_CONFIRM )) && [[ -z $ASK_MEMO_DIR ]]; then
      info "  Picture size: ${LG_FW}x${LG_FH}. Type the 4 corners as x,y x,y x,y x,y (pixels or %, any order), blank = skip this video."
      man=$(ask "Corners" "")
      if [[ -n $man ]] && fs_parse_corners "$man"; then FS_NQ=1; FS_QC[1]=$FS_MQ; FS_QS[1]=1; FS_PICKED=1
      else rm -rf -- "$FSD"; FSD=""; return 1; fi
    else
      info "  Tip: give the corners yourself:  --frame-corners \"x,y x,y x,y x,y\"  (top-left, top-right, bottom-right, bottom-left)"
      rm -rf -- "$FSD"; FSD=""; return 1
    fi
  fi
  pick=$FS_PICK; (( pick >= 1 && pick <= FS_NQ )) || pick=1
  if (( FS_PREVIEW || FS_CONFIRM )); then FS_PREV=$(unique_file "$dir" "${base}_frame_preview" png)
    fs_make_preview "$src" "$FS_PREV" && info "  Preview (numbered outlines): $(pretty "$FS_PREV")" || warn "  Could not make the preview picture."
  fi
  for (( i = 1; i <= FS_NQ; i++ )); do
    printf '    %d) %s\n' "$i" "$(awk -v Q="${FS_QC[i]}" -v SX="$LG_FW" -v AW="$FS_AW" -v SY="$LG_FH" -v AH="$FS_AH" -v S="${FS_QS[i]}" 'BEGIN{ split(Q, q, " "); printf "corners  %d,%d  %d,%d  %d,%d  %d,%d   (confidence %.0f%%)", q[1]*SX/AW, q[2]*SY/AH, q[3]*SX/AW, q[4]*SY/AH, q[5]*SX/AW, q[6]*SY/AH, q[7]*SX/AW, q[8]*SY/AH, S * 100 }')"
  done
  if (( FS_CONFIRM )) && [[ -z $FS_CORNERS ]] && [[ -z $ASK_MEMO_DIR ]]; then
    [[ -n $FS_PREV && -s $FS_PREV ]] && (( LOGO_AUTOOPEN )) && open_file "$FS_PREV"
    while true; do
      ans=$(ask "Which one?  1-$FS_NQ = use it   m = type the 4 corners   n = skip this video   p = open the preview" "$pick")
      case ${ans,,} in
        n*) rm -rf -- "$FSD"; FSD=""; return 1;;
        p*) [[ -n $FS_PREV ]] && open_file "$FS_PREV";;
        m*) man=$(ask "Corners x,y x,y x,y x,y (pixels or %)" "")
            if [[ -n $man ]] && fs_parse_corners "$man"; then FS_NQ=$(( FS_NQ + 1 )); FS_QC[FS_NQ]=$FS_MQ; FS_QS[FS_NQ]=1; pick=$FS_NQ; FS_PICKED=1; break
            else warn "  Use 4 points: x,y x,y x,y x,y"; fi;;
        [0-9]*) if [[ $ans =~ ^[0-9]+$ ]] && (( ans >= 1 && ans <= FS_NQ )); then pick=$ans; break; else warn "  There is no number $ans."; fi;;
        "") break;;
      esac
    done
  fi
  seed=${FS_QC[pick]}
  local -a tkargs=(-v MODE=track)
  if (( FS_PICKED )); then tkargs+=(-v SEED="$seed"); else tkargs+=(-v PICK="$pick"); fi
  if ! fs_track_run "$src" "$FSD/track.txt" "${tkargs[@]}"; then
    err "  Following the frame failed (see the log)."; rm -rf -- "$FSD"; FSD=""; return 2
  fi
  cnt=$(grep -c '^T ' "$FSD/track.txt"); lost=$(awk '$1 == "T" && $11 + 0 <= 0 { n++ } END { print n + 0 }' "$FSD/track.txt")
  weak=$(awk '$1 == "T" && $11 + 0 > 0 && $11 + 0 < 1 { n++ } END { print n + 0 }' "$FSD/track.txt")
  if (( lost * 100 > cnt * 60 )); then
    err "  The frame was lost in $lost of $cnt pictures - it cannot be followed here. Try --frame-detail high, or give the corners with --frame-corners."
    rm -rf -- "$FSD"; FSD=""; return 2
  fi
  (( lost * 100 > cnt * 10 )) && warn "  The frame was lost in $lost of $cnt pictures (it is bridged from the neighbouring ones)."
  (( weak > 0 )) && printf '  %sOne side had little contrast in %d of %d pictures - it was carried along with the others.%s\n' "$C_D" "$weak" "$cnt" "$C_0"
  if (( cnt > 40000 )); then warn "  $cnt pictures: the filter script will be very large. Cutting the video into parts (-S / -E) is safer."; fi
  # the graph
  local sx sy fpsv sm
  sx=$(awk -v w="$LG_FW" -v a="$FS_AW" 'BEGIN{ printf "%.6f", w / a }'); sy=$(awk -v h="$LG_FH" -v a="$FS_AH" 'BEGIN{ printf "%.6f", h / a }')
  sm=$FS_SMOOTH; [[ -z $sm && $FS_MODE == inplace ]] && sm=0.8
  awk -v SX="$sx" -v SY="$sy" -v W="$LG_FW" -v H="$LG_FH" -v FPS="$SRC_FPS" -v MODE="$FS_MODE" -v BG="$FS_BG" -v SMOOTH="${sm:-0}" \
      -v INSET="$FS_INSET" -v MARGIN="$FS_MARGIN" -v ASPECT="$FS_ASPECT" -v INFO="$FSD/info.txt" -f "$FSD/fs_paths.awk" "$FSD/track.txt" > "$FSD/graph.txt" 2>>"$LOG" \
    || { err "  Could not build the filter graph."; rm -rf -- "$FSD"; FSD=""; return 2; }
  [[ -s $FSD/graph.txt ]] || { err "  The filter graph is empty."; rm -rf -- "$FSD"; FSD=""; return 2; }
  FS_GRAPH=$(<"$FSD/graph.txt"); FS_INFO=$(<"$FSD/info.txt")
  ok "  Frame followed in $cnt pictures. $(awk '{ for (i = 1; i <= NF; i++) if ($i == "out") print "Result size " $(i + 1) }' <<<"$FS_INFO")  [mode: $FS_MODE$( (( FS_ALPHA )) && printf ', transparent outside' || { [[ $FS_MODE == lock || $FS_MODE == isolate ]] && printf ', black outside'; } )]"
  return 0
}
fs_install() {   # $1 = the encoder's working dir
  (( FS_TRF )) && [[ -s $FSD/stab.trf ]] && cp -f -- "$FSD/stab.trf" "$1/stab.trf"
  [[ -n $FSD ]] && rm -rf -- "$FSD"; FSD=""
  return 0
}
fs_defaults() {   # the dedicated tool keeps the picture quality (explicit options still win)
  CODEC=x264; CRF=16; SPEED=fast; HEIGHT=0; FPS=0; AUDIO=copy; TARGET_MB=0; SUFFIX="_stab"; PRESET_NAME="frame-stab"
  [[ -z $SUB_FILE ]] && SUB_MODE=off
  AUTOCROP=0
}
fs_pick_ext() {   # transparent output needs WebM (VP9 with alpha); the others keep the container of the source
  local e=${1##*.}; e=${e,,}
  FS_ALPHA=0
  if [[ $FS_BG == alpha && ( $FS_MODE == lock || $FS_MODE == isolate ) ]]; then FS_ALPHA=1; CODEC=vp9; OUT_EXT=webm; return 0; fi
  (( FS_KEEPEXT )) || return 0
  case $e in mp4|mkv|mov) OUT_EXT=$e;; esac
}
fs_detect_report() {   # vc --frame-detect FILE: shows what the finder sees, writes the preview, encodes nothing
  local f rc
  for f in "$@"; do
    printf '\n%s== Frame finder: %s ==%s\n' "$C_B" "$(basename -- "$f")" "$C_0"
    probe "$f" || continue
    FS_PREVIEW=1; [[ -z $FS_MODE || $FS_MODE == global ]] && FS_MODE=crop
    EDUR=$DUR; IN_OPTS=()
    fs_prepare "$f"; rc=$?
    (( rc == 0 )) && { ok "Done: the frame can be followed."; [[ -n $FSD ]] && rm -rf -- "$FSD"; FSD=""; }
  done
}
fs_tool_one() {   # menu tool: one video (pick_target / FORCE_TARGET) with questions
  local src t b sv_c sv_q sv_s sv_h sv_f sv_a sv_t sv_x sv_pn sv_p sv_cf sv_m sv_bg sv_sm sv_n sv_ac
  pick_target || return 1; src=$PICK_RESULT
  echo " 1) lock      - the frame stays in one place, the scene moves around it"
  echo " 2) isolate   - only the frame's content, in place, the rest black / transparent"
  echo " 3) crop      - only the frame's content, straightened and still (a new, smaller picture)"
  echo " 4) inplace   - the frame is steadied, the rest of the picture stays as it is"
  echo " 5) global    - no frame: steady the whole picture (like a phone's stabilizer)"
  t=$(ask "Which mode" "3"); b=black
  case $t in 1) t=lock;; 2) t=isolate;; 4) t=inplace;; 5) t=global;; *) t=crop;; esac
  if [[ $t == lock || $t == isolate ]]; then
    echo " 1) black outside   2) transparent outside (WebM with alpha)"
    [[ $(ask "Outside the frame" "1") == 2 ]] && b=alpha
  fi
  sv_c=$CODEC; sv_q=$CRF; sv_s=$SPEED; sv_h=$HEIGHT; sv_f=$FPS; sv_a=$AUDIO; sv_t=$TARGET_MB; sv_x=$SUFFIX; sv_pn=$PRESET_NAME; sv_p=$PARALLEL_JOBS
  sv_cf=$FS_CONFIRM; sv_m=$FS_MODE; sv_bg=$FS_BG; sv_sm=$SUB_MODE; sv_ac=$AUTOCROP
  fs_defaults; PARALLEL_JOBS=1; FS_MODE=$t; FS_BG=$b; FS_CONFIRM=1
  local -a saved=("${SELECTED[@]}")
  SELECTED=("$src"); run_batch; sv_n=$?
  SELECTED=("${saved[@]}")
  FS_MODE=$sv_m; FS_BG=$sv_bg; FS_CONFIRM=$sv_cf; PARALLEL_JOBS=$sv_p; SUB_MODE=$sv_sm; AUTOCROP=$sv_ac
  CODEC=$sv_c; CRF=$sv_q; SPEED=$sv_s; HEIGHT=$sv_h; FPS=$sv_f; AUDIO=$sv_a; TARGET_MB=$sv_t; SUFFIX=$sv_x; PRESET_NAME=$sv_pn
  return $sv_n
}

# ================================================================ AI ENGINE (v3.8.0)
# vc --enhance --enhance-preset ai FILE ...     (or --enhance-engine ai)
#   Real-ESRGAN (open source, BSD-3) run on the phone's CPU through ncnn. Nothing is bundled: the first time, vc downloads ncnn (source),
#   builds only the 19 layers the models need (a few minutes, once), compiles a small tool (vc_sr, embedded below) and downloads the model files.
#   Models (ncnn format, from the Upscayl model collection):
#     lite      Real-ESRGAN general v3 (compact)  2.4 MB   fast, very good on photos and video frames          (default)
#     standard  Real-ESRGAN x4plus                33 MB    the best quality for photos, about 15x slower
#     art       Real-ESRGAN x4plus anime 6B        9 MB    drawings, anime, illustrations
#   The models enlarge 4x; the result is then fitted to the size you asked for (2x by default) with a lanczos step - supersampling.
AI_MODEL=lite; AI_TILE=0; AI_THREADS=0; AI_INSTALL_ONLY=0; AI_STATUS_ONLY=0
AI_NCNN_TAG=20250916; AI_NCNN_COMMIT=${VC_NCNN_COMMIT-c4193aadbbb56582aa87b1850dd3d98fb8fd936d};      # the commit of that release on GitHub
AI_PINS=""      # "file=sha256 file=sha256" - fixed hashes; when empty, the hash of the first download is remembered and checked from then on
 AI_MODEL_BASE="https://raw.githubusercontent.com/upscayl/upscayl/main/resources/models"
AI_MF=""; AI_MB=0; AI_MP=0; AI_MD=""
ai_dir() { printf '%s' "${CONF_DIR:-$HOME/.config/vidcompress}/ai"; }
ai_model_info() {   # $1 lite|standard|art -> AI_MF (file name) AI_MB AI_MP (byte sizes) AI_MD ; rc 1 unknown
  case $1 in
    lite)     AI_MF=upscayl-lite-4x;     AI_MB=2435272;  AI_MP=5019;   AI_MD="Real-ESRGAN general v3 (compact) - fast";;
    standard) AI_MF=upscayl-standard-4x; AI_MB=33424520; AI_MP=116029; AI_MD="Real-ESRGAN x4plus - best quality, slow";;
    art)      AI_MF=digital-art-4x;      AI_MB=8943500;  AI_MP=30290;  AI_MD="Real-ESRGAN x4plus anime 6B - drawings / anime";;
    *) return 1;;
  esac
}
ai_has_engine() { [[ -x $(ai_dir)/bin/vc_sr ]]; }
ai_sha() { sha256sum -- "$1" 2>/dev/null | cut -d' ' -f1; }
ai_check_hash() {   # $1 file -> 0 when its SHA-256 is the expected one (the first time without a pin: remember it)
  local f=$1 n=${1##*/} sums=${1%/*}/SHA256SUMS have want="" p h x
  have=$(ai_sha "$f"); [[ ${#have} -eq 64 ]] || return 1
  for p in $AI_PINS; do [[ ${p%%=*} == "$n" ]] && want=${p#*=}; done
  if [[ -z $want && -s $sums ]]; then while read -r h x; do [[ $x == "$n" ]] && want=$h; done < "$sums"; fi
  if [[ -z $want ]]; then printf '%s  %s\n' "$have" "$n" >> "$sums"; return 0; fi
  [[ $have == "$want" ]] && return 0
  warn "  $n does not match its expected SHA-256 (changed or damaged). If a newer model is intended, delete its line in $sums."
  return 1
}
ai_has_model() {   # $1 name
  ai_model_info "$1" || return 1
  local d; d=$(ai_dir)/models
  [[ -s $d/$AI_MF.bin && -s $d/$AI_MF.param ]] && [[ $(fsize "$d/$AI_MF.bin") == "$AI_MB" && $(fsize "$d/$AI_MF.param") == "$AI_MP" ]] \
    && ai_check_hash "$d/$AI_MF.bin" && ai_check_hash "$d/$AI_MF.param"
}
ai_status() {
  local m d; d=$(ai_dir)
  if [[ ${1:-} == short ]]; then      # for the AI center: fits a phone screen
    printf '\n  Engine : %s\n' "$(ai_has_engine && echo "installed" || echo "not installed")"
    for m in lite standard art; do
      ai_model_info "$m"
      printf '  %-8s %-9s %s\n' "$m" "$(human $(( AI_MB + AI_MP )))" "$(ai_has_model "$m" && echo "ready" || echo "not downloaded")"
    done
    echo; return 0
  fi
  printf '\n%s== AI engine (Real-ESRGAN on the CPU) ==%s\n' "$C_B" "$C_0"
  if ai_has_engine; then ok "Engine: installed ($d/bin/vc_sr)"; else warn "Engine: not installed  (vc --ai-install builds it, once)"; fi
  for m in lite standard art; do
    ai_model_info "$m"
    if ai_has_model "$m"; then ok "Model $m: installed  - $AI_MD"
      printf '      sha256 %s  %s.bin\n      sha256 %s  %s.param\n' "$(ai_sha "$(ai_dir)/models/$AI_MF.bin")" "$AI_MF" "$(ai_sha "$(ai_dir)/models/$AI_MF.param")" "$AI_MF"
    else printf '  - Model %s: not downloaded  - %s (%s)\n' "$m" "$AI_MD" "$(human $(( AI_MB + AI_MP )))"; fi
  done
  echo
}
ai_fetch() {   # $1 url $2 file
  if command -v curl >/dev/null 2>&1; then curl -L -f -s --proto '=https' --proto-redir '=https' --retry 3 --connect-timeout 20 --speed-limit 512 --speed-time 60 -o "$2" "$1" >>"$LOG" 2>&1
  elif command -v wget >/dev/null 2>&1; then wget -q -T 60 -O "$2" "$1" >>"$LOG" 2>&1
  else err "Neither curl nor wget is installed (Termux: pkg install curl)."; return 1; fi
}
ai_get_model() {   # $1 name -> the two model files in place and checked
  local d f
  ai_model_info "$1" || { err "Unknown AI model: $1 (lite | standard | art)"; return 1; }
  ai_has_model "$1" && return 0
  d=$(ai_dir)/models; mkdir -p "$d" "$CONF_DIR"
  info "  Downloading the model '$1' ($(human $(( AI_MB + AI_MP )))) ..."
  for f in param bin; do
    UI_FILE="$d/$AI_MF.$f.part"; UI_TOTAL=$AI_MP; [[ $f == bin ]] && UI_TOTAL=$AI_MB
    ui_task "$1 $f" "$LOG" _pct_size ai_fetch "$AI_MODEL_BASE/$AI_MF.$f" "$d/$AI_MF.$f.part" || { err "  Download failed: $AI_MF.$f (is the internet on?)"; rm -f -- "$d/$AI_MF.$f.part"; return 1; }
    mv -f -- "$d/$AI_MF.$f.part" "$d/$AI_MF.$f"
  done
  ai_has_model "$1" || { err "  The downloaded model files have the wrong size or SHA-256 - removed. Try again."; rm -f -- "$d/$AI_MF".param "$d/$AI_MF".bin; return 1; }
  ok "  Model '$1' is ready."
}
ai_write_tool() {   # $1 file.cpp
  cat > "$1" <<'VC_SR_CPP_EOF'
// vc_sr - AI super-resolution (the Real-ESRGAN family, ncnn models) on the CPU.
//   vc_sr -m MODEL_PREFIX [-t TILE] [-j THREADS] -i INDIR -o OUTDIR      every picture in INDIR -> OUTDIR (png)
//   vc_sr -m MODEL_PREFIX [-t TILE] [-j THREADS] -I in.png -O out.png    one picture
// MODEL_PREFIX = path without .param / .bin ; the model makes 4x. Prints "PROGRESS i n seconds name" per picture.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cctype>
#include <string>
#include <vector>
#include <algorithm>
#include <chrono>
#include <dirent.h>
#include <sys/stat.h>
#include "net.h"
#include "cpu.h"
#include "simpleocv.h"

static const int SCALE = 4;

static bool has_ext(const std::string& n)
{
    size_t p = n.rfind('.');
    if (p == std::string::npos) return false;
    std::string e = n.substr(p + 1);
    for (auto& c : e) c = (char)tolower(c);
    return e == "png" || e == "jpg" || e == "jpeg" || e == "bmp";
}

static int upscale(ncnn::Net& net, const cv::Mat& bgr, cv::Mat& out, int tile, int pre)
{
    const int w = bgr.cols, h = bgr.rows;
    const int ntiles = ((w + tile - 1) / tile) * ((h + tile - 1) / tile);
    int ktile = 0;
    out.create(h * SCALE, w * SCALE, CV_8UC3);
    const float norm[3] = {1 / 255.f, 1 / 255.f, 1 / 255.f};
    for (int ty = 0; ty < h; ty += tile)
        for (int tx = 0; tx < w; tx += tile)
        {
            const int x0 = tx, y0 = ty, x1 = std::min(tx + tile, w), y1 = std::min(ty + tile, h);
            const int ix0 = x0 - pre, iy0 = y0 - pre, iw = (x1 + pre) - ix0, ih = (y1 + pre) - iy0;
            std::vector<unsigned char> buf((size_t)iw * ih * 3);
            for (int y = 0; y < ih; y++)
            {
                const int sy = std::min(std::max(iy0 + y, 0), h - 1);
                const unsigned char* src = bgr.data + (size_t)sy * w * 3;
                unsigned char* dst = &buf[(size_t)y * iw * 3];
                for (int x = 0; x < iw; x++)
                {
                    const int sx = std::min(std::max(ix0 + x, 0), w - 1);
                    dst[x * 3 + 0] = src[sx * 3 + 2];   // BGR -> RGB
                    dst[x * 3 + 1] = src[sx * 3 + 1];
                    dst[x * 3 + 2] = src[sx * 3 + 0];
                }
            }
            ncnn::Mat in = ncnn::Mat::from_pixels(buf.data(), ncnn::Mat::PIXEL_RGB, iw, ih);
            for (int c = 0; c < 3; c++)          // 0..255 -> 0..1 by hand (this ncnn is built without the Scale layer)
            {
                float* p = in.channel(c);
                for (int i = 0; i < iw * ih; i++) p[i] *= norm[c];
            }
            printf("TILE %d %d\n", ++ktile, ntiles);
            fflush(stdout);
            ncnn::Extractor ex = net.create_extractor();
            ex.input("data", in);
            ncnn::Mat o;
            if (ex.extract("output", o) != 0) return -1;
            for (int y = y0 * SCALE; y < y1 * SCALE; y++)
            {
                const int oy = y - iy0 * SCALE;
                unsigned char* dst = out.data + (size_t)y * w * SCALE * 3;
                const float* r = o.channel(0).row(oy);
                const float* g = o.channel(1).row(oy);
                const float* b = o.channel(2).row(oy);
                for (int x = x0 * SCALE; x < x1 * SCALE; x++)
                {
                    const int ox = x - ix0 * SCALE;
                    float v;
                    v = r[ox] * 255.f; dst[x * 3 + 2] = (unsigned char)(v < 0 ? 0 : (v > 255 ? 255 : v + 0.5f));
                    v = g[ox] * 255.f; dst[x * 3 + 1] = (unsigned char)(v < 0 ? 0 : (v > 255 ? 255 : v + 0.5f));
                    v = b[ox] * 255.f; dst[x * 3 + 0] = (unsigned char)(v < 0 ? 0 : (v > 255 ? 255 : v + 0.5f));
                }
            }
        }
    return 0;
}

int main(int argc, char** argv)
{
    std::string model, indir, outdir, in1, out1;
    int tile = 128, threads = 0;
    for (int i = 1; i < argc - 1; i += 2)
    {
        std::string a = argv[i];
        if (a == "-m") model = argv[i + 1];
        else if (a == "-t") tile = atoi(argv[i + 1]);
        else if (a == "-j") threads = atoi(argv[i + 1]);
        else if (a == "-i") indir = argv[i + 1];
        else if (a == "-o") outdir = argv[i + 1];
        else if (a == "-I") in1 = argv[i + 1];
        else if (a == "-O") out1 = argv[i + 1];
    }
    if (model.empty() || ((indir.empty() || outdir.empty()) && (in1.empty() || out1.empty())))
    {
        fprintf(stderr, "usage: vc_sr -m MODEL [-t TILE] [-j THREADS] (-i INDIR -o OUTDIR | -I in.png -O out.png)\n");
        return 2;
    }
    if (tile < 32) tile = 32;
    ncnn::set_cpu_powersave(2);   // the fast cores
    if (threads <= 0) { threads = ncnn::get_big_cpu_count(); if (threads <= 0) threads = ncnn::get_cpu_count(); }
    ncnn::Net net;
    net.opt.num_threads = threads;
    net.opt.lightmode = true;
    if (net.load_param((model + ".param").c_str()) != 0 || net.load_model((model + ".bin").c_str()) != 0)
    {
        fprintf(stderr, "cannot load the model %s\n", model.c_str());
        return 3;
    }
    std::vector<std::pair<std::string, std::string> > jobs;
    if (!in1.empty()) jobs.push_back(std::make_pair(in1, out1));
    else
    {
        std::vector<std::string> names;
        DIR* d = opendir(indir.c_str());
        if (!d) { fprintf(stderr, "cannot open %s\n", indir.c_str()); return 4; }
        while (struct dirent* e = readdir(d)) if (has_ext(e->d_name)) names.push_back(e->d_name);
        closedir(d);
        std::sort(names.begin(), names.end());
        mkdir(outdir.c_str(), 0755);
        for (auto& n : names)
        {
            std::string base = n.substr(0, n.rfind('.'));
            jobs.push_back(std::make_pair(indir + "/" + n, outdir + "/" + base + ".png"));
        }
    }
    int done = 0;
    for (auto& j : jobs)
    {
        auto t0 = std::chrono::steady_clock::now();
        cv::Mat src = cv::imread(j.first, 1), out;
        if (src.empty()) { fprintf(stderr, "cannot read %s\n", j.first.c_str()); return 5; }
        if (upscale(net, src, out, tile, 10) != 0) { fprintf(stderr, "the model failed on %s\n", j.first.c_str()); return 6; }
        if (!cv::imwrite(j.second, out)) { fprintf(stderr, "cannot write %s\n", j.second.c_str()); return 7; }
        double sec = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
        done++;
        printf("PROGRESS %d %d %.2f %s\n", done, (int)jobs.size(), sec, j.first.c_str());
        fflush(stdout);
    }
    return 0;
}
VC_SR_CPP_EOF
}
AI_LG=""
ai_step() {   # $1 step $2 title $3 rough percent of the whole install that is behind us
  printf '\n %sStep %s/4%s  %s %s(whole job ~%s%%)%s\n' "$C_B" "$1" "$C_0" "$2" "$C_D" "$3" "$C_0"
  printf '\n=== STEP %s/4: %s [%(%F %T)T]\n' "$1" "$2" -1 >>"$AI_LG"
}
ai_fail() {   # $1 what went wrong: message, the last error lines, and how to copy the report
  err "  $1"
  tr '\r' '\n' < "$AI_LG" | grep -E 'error:|Error:|undefined|cannot|unable|fatal|No space|Killed' | tail -n 5 | cut -c1-200 >&2
  warn "  Copy the report:  menu g (Logs) then 1,  or run:  vc --report"
}
ai_deps() {   # the tools the engine is built with: install only what is missing
  local t miss=()
  for t in git cmake make; do tool_have "$t" || miss+=("$t"); done
  tool_have clang++ || tool_have c++ || tool_have g++ || miss+=(clang)
  tool_have curl || tool_have wget || miss+=(curl)
  (( ${#miss[@]} == 0 )) && { ok "  Build tools: all present."; return 0; }
  info "  Missing build tools: ${miss[*]}"
  setup_run ai
  hash -r 2>/dev/null
  for t in git cmake make; do tool_have "$t" || { err "  '$t' is missing (Termux: pkg install $t). Report: vc --report"; return 1; }; done
  return 0
}
ai_ncnn_ready() {   # $1 work dir -> 0 = a finished ncnn build of the expected source is there; else prints why not
  local w=$1 f head
  for f in lib/libncnn.a include/ncnn/net.h include/ncnn/cpu.h include/ncnn/simpleocv.h; do [[ -s $w/inst/$f ]] || { echo "missing $f"; return 1; }; done
  [[ -z $AI_NCNN_COMMIT ]] && return 0
  head=$(git -C "$w/ncnn" rev-parse HEAD 2>/dev/null)
  [[ $head == "$AI_NCNN_COMMIT"* ]] || { echo "the source there is commit '${head:0:12}'"; return 1; }
}
ai_link_tool() {   # $1 source.cpp $2 ncnn prefix $3 program $4 compiler -> 0 = built and it starts
  local src=$1 inst=$2 out=$3 cxx=$4 omp libs
  # On Android ncnn uses the system's log and asset functions, so -llog -landroid must follow -lncnn (other systems do not have them)
  for omp in "-fopenmp" "-fopenmp -static-openmp" ""; do
    for libs in "-llog -landroid" ""; do
      echo "== link: ${omp:-no openmp flag} ${libs:-no android libs}"
      "$cxx" -O2 -std=c++11 $omp "$src" -I "$inst/include/ncnn" -L "$inst/lib" -lncnn $libs -o "$out" || continue
      "$out" </dev/null >/dev/null 2>&1; (( $? == 2 )) && return 0      # 2 = it runs and printed its usage
      echo "== the program was built but does not start"; rm -f -- "$out"
    done
  done
  return 1
}
ai_install_engine() {   # build ncnn (only the needed layers) and the inference tool. rc 0 ok
  local d w cxx="" name keep offs=() arch cfg=() jobs inst mem commit layer why t0=$SECONDS
  local -a copt=()
  ai_has_engine && return 0
  d=$(ai_dir); w=$d/work; mkdir -p "$d/bin" "$w"; AI_LG=$d/install.log
  [[ -s $AI_LG ]] && mv -f -- "$AI_LG" "$AI_LG.old"
  { printf 'VidCompress %s - AI engine install - %(%F %T)T\n' "$VERSION" -1; uname -a; } > "$AI_LG"
  info "  Building the AI engine (once; 5-25 min on a phone). Log: $(pretty "$AI_LG")"
  ai_deps || return 1
  for name in clang++ c++ g++; do command -v "$name" >/dev/null 2>&1 && { cxx=$name; break; }; done
  [[ -n $cxx ]] || { ai_fail "No C++ compiler found (Termux: pkg install clang)."; return 1; }
  inst=$w/inst
  if why=$(ai_ncnn_ready "$w"); then
    ok "  ncnn is already built (earlier run): steps 1-3 are skipped."
  else
    echo "not reusing an earlier build: $why" >>"$AI_LG"
    rm -rf -- "$w"; mkdir -p "$w"
    ai_step 1 "download the ncnn source" 0
    ui_task "clone ncnn" "$AI_LG" _pct_git env GIT_TERMINAL_PROMPT=0 git -c advice.detachedHead=false clone --progress --depth 1 \
      --branch "$AI_NCNN_TAG" https://github.com/Tencent/ncnn.git "$w/ncnn" || { ai_fail "Could not download ncnn from GitHub (is the internet on?)."; rm -rf -- "$w"; return 1; }
    if [[ -n $AI_NCNN_COMMIT ]]; then
      commit=$(git -C "$w/ncnn" rev-parse HEAD 2>/dev/null)
      [[ $commit == "$AI_NCNN_COMMIT"* ]] || { ai_fail "The downloaded ncnn source is not the expected commit ($AI_NCNN_COMMIT, got ${commit:0:7}) - not building it."; rm -rf -- "$w"; return 1; }
      ok "  source checked: commit ${commit:0:7}"
    fi
    # only the layers the Real-ESRGAN models use are built: the build is about 8x faster
    keep=" concat convolution eltwise input prelu split binaryop interp pixelshuffle padding packing cast crop relu clip reshape flatten permute memorydata "
    for layer in $(grep -o 'ncnn_add_layer([A-Za-z0-9_]*' "$w/ncnn/src/CMakeLists.txt" | sed 's/.*(//' | tr 'A-Z' 'a-z'); do [[ $keep == *" $layer "* ]] || offs+=(-DWITH_LAYER_"$layer"=OFF); done
    arch=$(uname -m)
    case $arch in
      x86_64|amd64) cfg=(-DNCNN_RUNTIME_CPU=OFF); grep -qw avx2 /proc/cpuinfo 2>/dev/null && cfg+=(-DNCNN_AVX2=ON) || cfg+=(-DNCNN_AVX2=OFF -DNCNN_AVX=OFF);;
    esac
    jobs=$(nproc 2>/dev/null || echo 2)
    mem=$(awk '/^MemAvailable:/ { printf "%d", $2 / 716800 }' /proc/meminfo 2>/dev/null)     # a C++ job needs about 700 MB
    [[ $mem =~ ^[0-9]+$ ]] && (( mem < jobs )) && jobs=$(( mem > 0 ? mem : 1 ))
    copt=(-S "$w/ncnn" -B "$w/build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$inst" -DCMAKE_INSTALL_LIBDIR=lib -DNCNN_VULKAN=OFF
      -DNCNN_BUILD_TOOLS=OFF -DNCNN_BUILD_EXAMPLES=OFF -DNCNN_BUILD_BENCHMARK=OFF -DNCNN_BUILD_TESTS=OFF -DNCNN_SHARED_LIB=OFF -DNCNN_SIMPLEOCV=ON
      -DNCNN_INT8=OFF -DNCNN_BF16=OFF -DNCNN_PIXEL_DRAWING=OFF -DNCNN_PIXEL_AFFINE=OFF -DNCNN_PIXEL_ROTATE=OFF -DNCNN_C_API=OFF -DNCNN_PYTHON=OFF)
    ai_step 2 "configure ($arch)" 3
    ui_task "cmake configure" "$AI_LG" - cmake "${copt[@]}" -DNCNN_OPENMP=ON "${cfg[@]}" "${offs[@]}" || {
      warn "  Configuring with OpenMP failed - trying without it (slower)."; rm -rf -- "$w/build"
      ui_task "cmake configure (no OpenMP)" "$AI_LG" - cmake "${copt[@]}" -DNCNN_OPENMP=OFF -DNCNN_SIMPLEOMP=ON "${cfg[@]}" "${offs[@]}" \
        || { ai_fail "The configuration failed."; return 1; }; }
    ai_step 3 "build ncnn ($jobs job(s), the long part)" 8
    ui_task "compiling ncnn" "$AI_LG" _pct_cmake cmake --build "$w/build" -j "$jobs" || {
      warn "  The build stopped - trying again with one job (less memory)."
      ui_task "compiling ncnn (1 job)" "$AI_LG" _pct_cmake cmake --build "$w/build" -j 1 || { ai_fail "The build failed."; return 1; }; }
    ui_task "installing ncnn" "$AI_LG" - cmake --install "$w/build" || { ai_fail "The build could not be installed."; return 1; }
  fi
  ai_step 4 "compile the AI tool" 95
  ai_write_tool "$w/vc_sr.cpp"
  : > "$d/link.log"
  if ! ui_task "compiling vc_sr" "$d/link.log" - ai_link_tool "$w/vc_sr.cpp" "$inst" "$d/bin/vc_sr" "$cxx"; then
    cat "$d/link.log" >>"$AI_LG"
    ai_fail "Compiling the tool failed."
    warn "  ncnn stays built: the next try only repeats step 4. (From zero: AI center > Delete AI.)"
    return 1
  fi
  cat "$d/link.log" >>"$AI_LG"
  rm -rf -- "$w"
  ai_has_engine || { ai_fail "The tool was not produced."; return 1; }
  ui_mmss $(( SECONDS - t0 )); ok "  AI engine installed in $UI_T."
  return 0
}
ai_install() {   # $1 model -> engine + model ready. rc 0 ok
  ai_install_engine && ai_get_model "${1:-$AI_MODEL}"
}
ai_ensure() {   # before an AI run: install what is missing (asks first when a person is there)
  local need="" ans
  ai_model_info "$AI_MODEL" || { err "Unknown AI model: $AI_MODEL (lite | standard | art)"; return 1; }
  ai_has_engine || need="the AI engine (built once from the ncnn source: needs git, cmake and a C++ compiler; a few minutes) "
  ai_has_model "$AI_MODEL" || need+="the model '$AI_MODEL' ($(human $(( AI_MB + AI_MP ))) download)"
  [[ -z $need ]] && return 0
  info "  The AI mode needs: $need"
  if (( ! AUTO )) && is_tty; then
    ans=$(ask "Download / build it now? (y/n)" "y")
    [[ ${ans,,} == y* ]] || { warn "  Skipped. (vc --ai-install does it later.)"; return 1; }
  elif (( ! AUTO )); then err "  Run  vc --ai-install  first (or add -y to let vc do it)."; return 1; fi
  ai_install "$AI_MODEL"
}

# ================================================================ ENHANCER (v3.7.0)
# vc --enhance FILE ...   (pictures and videos)
#   Looks at the material first (noise, block artefacts, softness, brightness, colour - on small crops at full resolution), then builds
#   the chain it needs and nothing more:  deblock -> denoise -> deband -> upscale (lanczos) -> detail (CAS + clarity) -> tone / colour -> grain.
#   Clean material is left alone; noisy / blocky / soft / dark / faded material gets exactly what it lacks. Everything is plain ffmpeg + awk.
#   An AI upscaler (realesrgan / realsr / waifu2x ncnn, or your own command) is used when it is installed (--enhance-engine).
ENH_TOOL_MODE=""; ENH_MODE=0; ENH_PRESET=auto; ENH_LEVEL=2; ENH_SCALE=""; ENH_DENOISE=auto; ENH_DEBLOCK=auto; ENH_SHARPEN=auto; ENH_COLOR=auto; ENH_GRAIN=auto
ENH_ENGINE=auto; ENH_AI_CMD=""; ENH_AI_MODEL=""; ENH_FPS=""; ENH_IMGFMT=""; ENH_VF=""; ENH_ANALYZE_ONLY=0; ENH_AI_MAXFRAMES=1500; ENH_AI_MAXMIN=180
EN_NOISE=0; EN_BLOCK=1; EN_SOFT=0.64; EN_YAVG=110; EN_YLOW=25; EN_YHIGH=215; EN_SAT=40; EN_W=0; EN_H=0; EN_OUTW=0; EN_OUTH=0; EN_PLAN=""; ENH_D=""
EN_PRE=""; EN_UP=""; EN_DET=""; EN_TONE=""; EN_GRAINF=""; EN_AI_KIND=""; EN_AI_FACTOR=4; EN_SF=1
enh_probe_img() {   # $1 picture -> EN_W EN_H
  local r
  r=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$1" 2>/dev/null | head -1)
  EN_W=${r%%,*}; EN_H=${r##*,}
  [[ $EN_W =~ ^[0-9]+$ && $EN_H =~ ^[0-9]+$ ]] && (( EN_W > 0 && EN_H > 0 ))
}
enh_analyze() { spin_start "analysing"; enh_analyze_run "$@"; local rc=$?; spin_stop; return $rc; }
enh_analyze_run() {   # $1 src $2 1 = a picture, 0 = a video (needs EN_W EN_H and DUR) -> EN_NOISE EN_BLOCK EN_SOFT EN_YAVG EN_YLOW EN_YHIGH EN_SAT
  local src=$1 isimg=$2 k n=6 t cw ch res ss
  EN_NOISE=0; EN_BLOCK=1; EN_SOFT=0.64; EN_YAVG=110; EN_YLOW=25; EN_YHIGH=215; EN_SAT=40
  cw=$(( EN_W < 448 ? EN_W : 448 )); ch=$(( EN_H < 252 ? EN_H : 252 ))
  (( cw >= 48 && ch >= 48 )) || return 1
  [[ -d $ENH_D ]] || return 1
  rm -f -- "$ENH_D"/crops.raw "$ENH_D"/st*.txt
  (( isimg )) && n=1
  for (( k = 1; k <= n; k++ )); do
    ss=(); t=$(awk -v d="${DUR:-0}" -v k="$k" -v n="$n" 'BEGIN{ printf "%.3f", d * k / (n + 1) }')
    (( isimg )) || ss=(-ss "$t")
    ffmpeg -nostdin -v error "${ss[@]}" -i "$src" -frames:v 1 -an -sn -dn \
      -filter_complex "[0:v]format=yuv420p,split[a][b];[a]crop=$cw:$ch:(iw-$cw)/2:(ih-$ch)/2,format=gray[g];[b]scale=320:-2,signalstats,metadata=print:file=$ENH_D/st$k.txt[x]" \
      -map "[g]" -frames:v 1 -f rawvideo -pix_fmt gray - -map "[x]" -frames:v 1 -f null /dev/null >> "$ENH_D/crops.raw" 2>>"$LOG" || true
  done
  [[ -s $ENH_D/crops.raw ]] || return 1
  res=$(od -An -v -tu1 -w"$cw" "$ENH_D/crops.raw" | awk -v CW="$cw" -v CH="$ch" '
    function med(A, n,    i, j, t) { for (i = 1; i < n; i++) { t = A[i]; j = i - 1; while (j >= 0 && A[j] > t) { A[j + 1] = A[j]; j-- } A[j + 1] = t } return A[int(n / 2)] }
    { r = NR - 1; f = int(r / CH); y = r - f * CH; b = (f * CH + y) * CW; for (x = 0; x < CW; x++) P[b + x] = $(x + 1) + 0; if (f + 1 > NF_) NF_ = f + 1 }
    END {
      for (f = 0; f < NF_; f++) {
        o = f * CH * CW; nb = 0
        for (by = 1; by + 16 <= CH - 1; by += 16) for (bx = 1; bx + 16 <= CW - 1; bx += 16) {      # noise: Immerkaer, per 16x16 block, the quiet blocks
          s = 0
          for (y = by; y < by + 16; y++) { i = o + y * CW + bx
            for (x = 0; x < 16; x++) { l = P[i - CW - 1] - 2 * P[i - CW] + P[i - CW + 1] - 2 * P[i - 1] + 4 * P[i] - 2 * P[i + 1] + P[i + CW - 1] - 2 * P[i + CW] + P[i + CW + 1]; s += (l < 0 ? -l : l); i++ } }
          BS[nb++] = 1.2533 * s / (6 * 256) }
        for (i = 1; i < nb; i++) { t = BS[i]; j = i - 1; while (j >= 0 && BS[j] > t) { BS[j + 1] = BS[j]; j-- } BS[j + 1] = t }
        NZ[f] = (nb > 0 ? BS[int(nb * 0.2)] : 0)
        for (k = 0; k < 8; k++) { SH[k] = 0; SV[k] = 0; CH_[k] = 0; CV_[k] = 0 }
        d1 = 0; n1 = 0; d2 = 0; n2 = 0
        for (y = 0; y < CH - 2; y++) { i = o + y * CW
          for (x = 0; x < CW - 2; x++) { v = P[i + x]
            a = P[i + x + 1] - v; if (a < 0) a = -a; SH[x % 8] += a; CH_[x % 8]++; d1 += a; n1++
            c = P[i + x + CW] - v; if (c < 0) c = -c; SV[y % 8] += c; CV_[y % 8]++; d1 += c; n1++
            a = P[i + x + 2] - v; if (a < 0) a = -a; d2 += a; n2++
            c = P[i + x + 2 * CW] - v; if (c < 0) c = -c; d2 += c; n2++ } }
        rh = 0; rv = 0
        for (pass = 0; pass < 2; pass++) { b1 = 0; b2 = 0
          for (k = 0; k < 8; k++) { m = (pass ? SV[k] / CV_[k] : SH[k] / CH_[k]); if (m > b1) { b2 = b1; b1 = m } else if (m > b2) b2 = m }
          if (pass) rv = (b2 > 0 ? b1 / b2 : 1); else rh = (b2 > 0 ? b1 / b2 : 1) }
        BL[f] = (rh + rv) / 2; SF[f] = (d2 > 0 ? (d1 / n1) / (d2 / n2) : 0.64)
      }
      printf "%.3f %.3f %.3f\n", med(NZ, NF_), med(BL, NF_), med(SF, NF_)
    }')
  read -r EN_NOISE EN_BLOCK EN_SOFT <<<"$res"
  [[ -n $EN_NOISE && -n $EN_BLOCK && -n $EN_SOFT ]] || return 1
  res=$(cat "$ENH_D"/st*.txt 2>/dev/null | awk -F= '
    /signalstats.YAVG=/ { ya += $2; na++ }  /signalstats.YLOW=/ { yl += $2; nl++ }  /signalstats.YHIGH=/ { yh += $2; nh++ }  /signalstats.SATAVG=/ { sa += $2; ns++ }
    END { if (na) printf "%.1f %.1f %.1f %.1f\n", ya / na, yl / nl, yh / nh, sa / ns }')
  [[ -n $res ]] && read -r EN_YAVG EN_YLOW EN_YHIGH EN_SAT <<<"$res"
  return 0
}
enh_plan() {   # $1 1 = a picture, 0 = a video  $2 1 = an AI upscaler will do the enlarging  -> EN_PRE EN_UP EN_DET EN_TONE EN_GRAINF EN_OUTW EN_OUTH EN_PLAN
  local out line
  out=$(awk -v ISIMG="$1" -v AI="${2:-0}" -v W="$EN_W" -v H="$EN_H" -v N="$EN_NOISE" -v B="$EN_BLOCK" -v S="$EN_SOFT" -v YA="$EN_YAVG" -v YL="$EN_YLOW" -v YH="$EN_YHIGH" -v SA="$EN_SAT" \
    -v LEVEL="$ENH_LEVEL" -v PRESET="$ENH_PRESET" -v SCALE="$ENH_SCALE" -v DN="$ENH_DENOISE" -v DB="$ENH_DEBLOCK" -v SH="$ENH_SHARPEN" -v CO="$ENH_COLOR" -v GR="$ENH_GRAIN" -v FPS="$ENH_FPS" '
    function clip(v, a, b) { return v < a ? a : (v > b ? b : v) }
    function ab(v) { return v < 0 ? -v : v }
    BEGIN {
      L = LEVEL + 0; if (PRESET == "restore" && L < 3) L++
      # ---- size
      sf = 1; explicit = 0; s = SCALE
      if (s == "" || s == "auto") {
        if (PRESET == "upscale" || PRESET == "ai") sf = 2
        else if (PRESET != "clean" && PRESET != "crisp") { if (ISIMG) { if (W * H < 1100000) sf = 2 } else if (H <= 540 && W <= 960) sf = 2 }
      } else if (s == "none" || s == "1x" || s == "off") sf = 1
      else if (s ~ /^[0-9.]+x$/) sf = substr(s, 1, length(s) - 1) + 0
      else if (s ~ /^[0-9]+p$/) sf = substr(s, 1, length(s) - 1) / H
      else if (s ~ /^[0-9]+x[0-9]+$/) { split(s, d, "x"); ow = d[1] + 0; oh = d[2] + 0; sf = (ow / W > oh / H ? ow / W : oh / H); explicit = 1 }
      else { print "ERR the scale must be auto, none, 2x, 3x, 1080p or 1920x1080"; exit 1 }
      if (sf < 0.25 || sf > 8) { print "ERR the scale factor must be between 0.25 and 8"; exit 1 }
      if (!explicit) { ow = int(W * sf / 2 + 0.5) * 2; oh = int(H * sf / 2 + 0.5) * 2 }
      ow = int(ow / 2) * 2; oh = int(oh / 2) * 2
      if (oh > 4400 || ow > 7900) { print "ERR the result would be larger than 8K"; exit 1 }
      # ---- deblock + denoise. Measured on real photos: for compressed (blocky) material a denoiser helps more than a deblocker, so the block level
      #      also drives the denoise strength; sharpening is held back on damaged material.
      tf = (L == 1 ? 1.25 : (L == 3 ? 0.8 : 1.0))
      dnN = (N < 1.6 * tf ? 0 : (N < 2.3 * tf ? 1 : (N < 3.2 * tf ? 2 : 3)))      # natural photo grain measures up to ~1.3, so the bar sits above it
      if (ISIMG) dnB = (B < 1.12 ? 0 : (B < 1.3 ? 1 : (B < 1.6 ? 2 : 3)))
      else dnB = (B < 1.2 ? 0 : (B < 1.45 ? 1 : (B < 1.8 ? 2 : 3)))        # video: measured - heavier filtering lowered the fidelity, so it starts later
      t = DB
      if (t == "" || t == "auto") db = (ISIMG ? (B < 1.3 ? 0 : (B < 1.6 ? 1 : 2)) : (B < 1.3 ? 0 : (B < 1.8 ? 1 : 2)))
      else if (t == "off") db = 0; else if (t == "on") db = 2; else db = t + 0
      pre = ""
      if (db == 1) pre = "deblock=filter=weak:block=8:alpha=0.098:beta=0.05"
      else if (db == 2) pre = "deblock=filter=weak:block=8:alpha=0.14:beta=0.07"
      else if (db >= 3) pre = "deblock=filter=strong:block=8:alpha=0.18:beta=0.09"
      t = DN; auto = (t == "" || t == "auto")
      if (auto) dn = (dnN > dnB ? dnN : dnB); else if (t == "off") dn = 0; else if (t == "on") dn = 2; else dn = t + 0
      if (PRESET == "restore" && dn == 0 && (N >= 1.0 || B >= 1.08)) dn = 1
      sg = 0
      if (dn > 0) {
        if (ISIMG) {
          if (auto) { a1 = (dnN > 0 ? 2.0 * N * (L == 3 ? 1.15 : 1) : 0); a2 = (dnB > 0 ? 2 + 4 * (B - 1) : 0); sg = (a1 > a2 ? a1 : a2); if (sg < 2) sg = 2.5 }
          else sg = (dn == 1 ? 3 : (dn == 2 ? 5 : 8))
          sg = clip(sg, 2, 10); f = sprintf("dctdnoiz=sigma=%.1f", sg)
        } else f = (dn == 1 ? "hqdn3d=1.4:1.1:3:2.5" : (dn == 2 ? "hqdn3d=3:2.4:6:5" : "hqdn3d=5:4:9:8"))
        pre = pre (pre != "" ? "," : "") f
      }
      if ((dnB >= 2 || PRESET == "restore") && L >= 2) pre = pre (pre != "" ? "," : "") "gradfun=strength=0.9:radius=16"
      if (FPS != "" && !ISIMG) pre = pre (pre != "" ? "," : "") sprintf("minterpolate=fps=%s:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1", FPS)
      # ---- upscale
      up = ""
      if (sf != 1 || explicit) up = sprintf("scale=%d:%d:flags=lanczos+accurate_rnd+full_chroma_int", ow, oh)
      # ---- detail: CAS gives detail without halos (it raised PSNR and SSIM on clean enlargements); the wide "clarity" boost is a taste thing -> level 3 / crisp only
      cas = 0
      t = SH
      if (t == "off") cas = 0
      else if (t != "" && t != "auto" && t != "on") cas = t + 0
      else {
        if (sf > 1.05) cas = 0.38 + 0.12 * (L - 1); else cas = (S < 0.60 ? 0.30 : 0.18) + 0.06 * (L - 1)
        if (S < 0.57) cas += 0.08
        if (N > 2.0) cas *= 0.6; if (N > 3.0) cas *= 0.5
        if (B >= 1.12) cas *= 0.65
        if (PRESET == "crisp") cas += 0.15
        if (PRESET == "clean") cas = 0
        if (AI) cas *= 0.4
      }
      cas = clip(cas, 0, 0.85)
      det = ""
      if (cas >= 0.08) det = sprintf("cas=strength=%.2f", cas)
      cl = 0
      if (t != "off" && (L >= 3 || PRESET == "crisp") && N < 2.0 && B < 1.12 && PRESET != "clean" && !AI) cl = 0.12 + (PRESET == "crisp" ? 0.08 : 0) + (L >= 3 ? 0.06 : 0)
      if (cl > 0) det = det (det != "" ? "," : "") sprintf("unsharp=13:13:%.2f:13:13:0", cl)
      # ---- tone and colour: careful - a dark or low-colour picture is often meant to be that way, so only the clearly flat is touched
      tone = ""
      t = CO
      if (t == "on" || (t != "off" && L >= 2 && PRESET != "clean")) {
        g = 1
        if ((t == "on" || L >= 3) && YA < 80 && YH > 60) g = 1 + 0.10 * (80 - YA) / 40
        else if (YA > 185) g = 0.96
        g = clip(g, 0.94, 1.12)
        c = 1; rg = YH - YL; if (rg < 70 && YA > 70 && YA < 190) c = 1 + 0.07 * (70 - rg) / 30
        c = clip(c, 1, 1.08)
        sa = 1; if (SA >= 3 && SA < 14) sa = 1.08 + 0.06 * (14 - SA) / 11
        if (ab(g - 1) > 0.015 || ab(c - 1) > 0.015 || ab(sa - 1) > 0.015) tone = sprintf("eq=gamma=%.3f:contrast=%.3f:saturation=%.3f", g, c, sa)
      }
      # ---- grain after a strong clean-up (stops the waxy look)
      gr = ""
      t = GR
      if (t == "on" || (t == "auto" && dn >= 3 && L >= 2)) gr = (ISIMG ? "noise=alls=1.5:allf=u" : "noise=alls=2:allf=t")
      info = sprintf("noise %.1f, block artefacts x%.2f, softness %.2f, brightness %d, saturation %d  ->", N, B, S, YA, SA)
      n = 0
      if (db > 0) { info = info " deblock(" db ")"; n++ }
      if (dn > 0) { info = info " denoise(" dn ")"; n++ }
      if (sf != 1 || explicit) { info = info sprintf(" enlarge %dx%d -> %dx%d", W, H, ow, oh); n++ }
      if (cas >= 0.08) { info = info sprintf(" sharpen(%.2f)", cas); n++ }
      if (cl > 0) { info = info sprintf(" clarity(%.2f)", cl); n++ }
      if (tone != "") { info = info " tone/colour"; n++ }
      if (gr != "") { info = info " grain"; n++ }
      if (FPS != "" && !ISIMG) { info = info " fps->" FPS; n++ }
      if (n == 0) info = info " nothing needed (the material is clean)"
      print "PRE " pre; print "UP " up; print "DET " det; print "TONE " tone; print "GRAIN " gr; print "OUT " ow " " oh; print "SF " sf; print "INFO " info
    }')
  if [[ $out == ERR* ]]; then err "${out#ERR }"; return 1; fi
  EN_PRE=""; EN_UP=""; EN_DET=""; EN_TONE=""; EN_GRAINF=""; EN_PLAN=""
  while read -r line; do
    case $line in
      "PRE "*) EN_PRE=${line#PRE };; "UP "*) EN_UP=${line#UP };; "DET "*) EN_DET=${line#DET };; "TONE "*) EN_TONE=${line#TONE };;
      "GRAIN "*) EN_GRAINF=${line#GRAIN };; "OUT "*) read -r EN_OUTW EN_OUTH <<<"${line#OUT }";; "SF "*) EN_SF=${line#SF };; "INFO "*) EN_PLAN=${line#INFO };;
    esac
  done <<<"$out"
  return 0
}
enh_chain() {   # the whole classic chain (pre + enlarge + detail + tone + grain) as one filter string
  local p=() x
  for x in "$EN_PRE" "$EN_UP" "$EN_DET" "$EN_TONE" "$EN_GRAINF"; do [[ -n $x ]] && p+=("$x"); done
  (IFS=,; printf '%s' "${p[*]}")
}
enh_ai_find() {   # -> EN_AI_KIND ; rc 0 = an AI upscaler can be used
  local b
  EN_AI_KIND=""
  [[ $ENH_ENGINE == classic ]] && return 1
  if [[ -n $ENH_AI_CMD ]]; then EN_AI_KIND=custom; return 0; fi
  if [[ $ENH_ENGINE == ai ]] && ai_has_engine && ai_has_model "$AI_MODEL"; then EN_AI_KIND=vcsr; return 0; fi
  for b in realesrgan-ncnn-vulkan realsr-ncnn-vulkan waifu2x-ncnn-vulkan; do
    command -v "$b" >/dev/null 2>&1 && { EN_AI_KIND=$b; return 0; }
  done
  return 1
}
enh_ai_run() {   # $1 folder with pictures $2 folder for the enlarged ones $3 wanted factor -> EN_AI_FACTOR ; rc 0 ok
  local c tile rc
  case $EN_AI_KIND in
    vcsr)
      EN_AI_FACTOR=4; ai_model_info "$AI_MODEL"
      tile=$AI_TILE; (( tile > 0 )) || { [[ $AI_MODEL == lite ]] && tile=128 || tile=96; }
      local total; total=$(find "$1" -maxdepth 1 -type f | wc -l); (( total > 0 )) || total=1
      spin_start "AI upscaling"
      "$(ai_dir)/bin/vc_sr" -m "$(ai_dir)/models/$AI_MF" -t "$tile" -j "$AI_THREADS" -i "$1" -o "$2" 2>>"$LOG" | {
        local key a b rest done_=0 tk=0 tn=1 t0=$SECONDS p el x
        while read -r key a b rest; do
          case $key in TILE) tk=$a; tn=$b;; PROGRESS) done_=$a; tk=0;; *) continue;; esac
          (( tn > 0 )) || tn=1
          p=$(( (done_ * 1000 + tk * 1000 / tn) / (total * 10) )); (( p > 100 )) && p=100
          el=$(( SECONDS - t0 )); x="picture $(( done_ < total ? done_ + 1 : total ))/$total"
          (( p >= 3 )) && { ui_mmss $(( el * (100 - p) / p )); x+=" · left $UI_T"; }
          spin_set "$p" "$x"
        done
      }
      rc=${PIPESTATUS[0]}; spin_stop
      return "$rc";;
    realesrgan-ncnn-vulkan) EN_AI_FACTOR=4; realesrgan-ncnn-vulkan -i "$1" -o "$2" -n "${ENH_AI_MODEL:-realesrgan-x4plus}" -s 4 -f png >>"$LOG" 2>&1;;
    realsr-ncnn-vulkan)     EN_AI_FACTOR=4; realsr-ncnn-vulkan -i "$1" -o "$2" -s 4 -f png >>"$LOG" 2>&1;;
    waifu2x-ncnn-vulkan)    EN_AI_FACTOR=2; waifu2x-ncnn-vulkan -i "$1" -o "$2" -n 1 -s 2 -f png >>"$LOG" 2>&1;;
    custom)
      EN_AI_FACTOR=$(awk -v s="$3" 'BEGIN{ printf "%d", (s > int(s) ? int(s) + 1 : int(s)) }'); (( EN_AI_FACTOR < 2 )) && EN_AI_FACTOR=2
      c=${ENH_AI_CMD//\{indir\}/\"$1\"}; c=${c//\{outdir\}/\"$2\"}; c=${c//\{scale\}/$EN_AI_FACTOR}
      eval "$c" >>"$LOG" 2>&1;;
    *) return 1;;
  esac
}
enh_prepare() {   # $1 video -> ENH_VF  (the classic engine, inside the normal encode). rc 0 ok, 2 error
  local src=$1
  ENH_VF=""; ENH_D=$(mktemp -d) || return 2
  EN_W=$SRC_W; EN_H=$SRC_H; DUR=${DUR:-$EDUR}
  if enh_analyze "$src" 0; then :; else warn "  Could not measure the video - using the defaults."; fi
  enh_plan 0 0 || { rm -rf -- "$ENH_D"; ENH_D=""; return 2; }
  ENH_VF=$(enh_chain)
  info "  $EN_PLAN"
  rm -rf -- "$ENH_D"; ENH_D=""
  return 0
}
enh_defaults() {   # the dedicated tool keeps the quality (explicit options still win)
  CODEC=x264; CRF=15; SPEED=medium; HEIGHT=0; FPS=0; AUDIO=copy; TARGET_MB=0; SUFFIX="_enhanced"; PRESET_NAME="enhance"
  DENOISE=0; AUTOCROP=0
  [[ -z $SUB_FILE ]] && SUB_MODE=off
}
enh_image_one() {   # $1 picture -> <name>_enhanced.<ext>
  local src=$1 name base ext fmt dst dir in_sz out_sz t0=$SECONDS vf ai=0 w1 w2 rc=0 q=() od
  name=$(basename -- "$src"); ext=${name##*.}; ext=${ext,,}; base=${name%.*}
  in_sz=$(fsize "$src")
  ENH_D=$(mktemp -d) || { err "Cannot create temp dir."; return 1; }
  if ! enh_probe_img "$src"; then
    err "Cannot read: $name"; add_result "$name" "-" "-" "-" "-" "FAILED (unreadable)" "$src" ""; tally fail; rm -rf -- "$ENH_D"; ENH_D=""; return 1
  fi
  DUR=0
  printf '  %s%dx%d  %s%s\n' "$C_D" "$EN_W" "$EN_H" "$(human "$in_sz")" "$C_0"
  enh_analyze "$src" 1 || warn "  Could not measure the picture - using the defaults."
  enh_ai_find && ai=1
  if (( ai )) && (( EN_W * EN_H > 2500000 )); then warn "  This picture is already large ($(( EN_W * EN_H / 1000000 )) MP): the AI would need too much memory - using the classic engine."; ai=0; fi
  enh_plan 1 "$ai" || { add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (plan)" "$src" ""; tally fail; rm -rf -- "$ENH_D"; ENH_D=""; return 1; }
  if (( ai )) && awk -v s="$EN_SF" 'BEGIN{ exit !(s >= 1.5) }'; then info "  Engine: $EN_AI_KIND (AI) + the classic finishing"; else ai=0; enh_plan 1 0 >/dev/null; fi
  info "  $EN_PLAN"
  if (( ENH_ANALYZE_ONLY )); then rm -rf -- "$ENH_D"; ENH_D=""; return 0; fi
  case ${ENH_IMGFMT:-same} in
    same) case $ext in jpg|jpeg) fmt=jpg;; webp) fmt=webp;; png) fmt=png;; *) fmt=png;; esac;;
    jpg|jpeg) fmt=jpg;; webp) fmt=webp;; *) fmt=png;;
  esac
  dir=${OUTDIR:-$(dirname -- "$src")}; mkdir -p "$dir"
  dst=$(unique_file "$dir" "${base}_enhanced" "$fmt")
  case $fmt in
    jpg)  q=(-q:v 1 -qmin 1 -qmax 2 -pix_fmt yuvj444p);;
    webp) q=(-c:v libwebp -quality 97 -compression_level 6);;
    *)    q=(-compression_level 6);;
  esac
  if (( ai )); then
    mkdir -p "$ENH_D/in" "$ENH_D/out"
    vf=${EN_PRE:-null}
    ffmpeg -nostdin -v error -y -i "$src" -vf "$vf" -frames:v 1 "$ENH_D/in/p.png" 2>>"$LOG" || rc=1
    (( rc == 0 )) && { enh_ai_run "$ENH_D/in" "$ENH_D/out" "$EN_SF" || rc=1; }
    [[ -s $ENH_D/out/p.png ]] || rc=1
    if (( rc == 0 )); then
      vf=$(awk -v w="$EN_OUTW" -v h="$EN_OUTH" 'BEGIN{ printf "scale=%d:%d:flags=lanczos+accurate_rnd+full_chroma_int", w, h }')
      local x; for x in "$EN_DET" "$EN_TONE" "$EN_GRAINF"; do [[ -n $x ]] && vf+=",$x"; done
      ffmpeg -nostdin -v error -y -i "$ENH_D/out/p.png" -vf "$vf" -frames:v 1 "${q[@]}" "$dst" 2>>"$LOG" || rc=1
    else
      warn "  The AI upscaler did not produce a picture - using the classic engine."
      ai=0; enh_plan 1 0 >/dev/null
    fi
  fi
  if (( ! ai )); then
    rc=0; vf=$(enh_chain); [[ -n $vf ]] || vf=null
    ffmpeg -nostdin -v error -y -i "$src" -vf "$vf" -frames:v 1 "${q[@]}" "$dst" 2>>"$LOG" || rc=1
  fi
  rm -rf -- "$ENH_D"; ENH_D=""
  if (( rc != 0 )) || [[ ! -s $dst ]]; then
    err "  Failed: $name (see the log)"; rm -f -- "$dst"
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED" "$src" ""; tally fail; return 1
  fi
  out_sz=$(fsize "$dst")
  ok "$(basename -- "$dst")  $(human "$in_sz") -> $(human "$out_sz")   ${EN_OUTW}x${EN_OUTH}"
  add_result "$name" "$(human "$in_sz")" "$(human "$out_sz")" "${EN_OUTW}x${EN_OUTH}" "$(fmt_time $(( SECONDS - t0 )))" "OK" "$src" "$dst"
  tally ok "$in_sz" "$out_sz"
  return 0
}
enh_true_fps() {   # $1 video -> pictures per second really shown in the chosen part (from the time stamps; "" = unknown)
  ffprobe -v error -select_streams v:0 -show_entries packet=pts_time -of csv=p=0 -- "$1" 2>/dev/null | awk -F, -v a="${TRIM_START:-0}" -v len="$EDUR" '
    $1 ~ /^-?[0-9]+(\.[0-9]+)?$/ { T[++n] = $1 + 0; if (n == 1 || $1 + 0 < z) z = $1 + 0 }
    END { for (i = 1; i <= n; i++) { t = T[i] - z; if (t < a - 0.0005 || t >= a + len) continue; c++; if (c == 1 || t < mn) mn = t; if (c == 1 || t > mx) mx = t }
          if (c > 1 && mx > mn) printf "%.6f", (c - 1) / (mx - mn) }'
}
enh_ai_video() {   # $1 video: frames -> AI upscaler -> encode (with the classic finishing and the original audio)
  local src=$1 name base dst dir in_sz out_sz t0=$SECONDS nfr fps rc=0 vf x
  name=$(basename -- "$src"); base=${name%.*}; in_sz=$(fsize "$src")
  probe "$src" || { err "Cannot read: $name"; add_result "$name" "-" "-" "-" "-" "FAILED (unreadable)" "$src" ""; tally fail; return 1; }
  calc_edur || { err "Trim range is outside the video."; tally fail; return 1; }
  EN_W=$SRC_W; EN_H=$SRC_H; DUR=${DUR:-$EDUR}
  fps=$(enh_true_fps "$src")          # the real average rate: keeps the length of variable-rate phone videos (in any container)
  awk -v f="${fps:-0}" 'BEGIN{ exit !(f > 0) }' || fps=$SRC_FPS
  nfr=$(awk -v d="$EDUR" -v f="$fps" 'BEGIN{ printf "%d", d * f + 0.5 }')
  if (( nfr > ENH_AI_MAXFRAMES )); then
    warn "  $nfr pictures: too many for the frame-by-frame AI route (limit $ENH_AI_MAXFRAMES, --enhance-ai-max). Cut with -S / -E, or use --enhance-engine classic."
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "SKIPPED (too long for AI)" "$src" ""; return 0
  fi
  ENH_D=$(mktemp -d) || return 1
  mkdir -p "$ENH_D/in" "$ENH_D/out"
  enh_analyze "$src" 0 || warn "  Could not measure the video - using the defaults."
  enh_plan 0 1 || { rm -rf -- "$ENH_D"; ENH_D=""; return 1; }
  info "  Engine: $EN_AI_KIND (AI) + the classic finishing"; info "  $EN_PLAN"
  local free need; free=$(free_bytes "$ENH_D"); need=$(awk -v n="$nfr" -v w="$EN_W" -v h="$EN_H" 'BEGIN{ printf "%.0f", n * w * h * 20 }')
  if (( free > 0 && free < need )); then
    warn "  Not enough free space for the AI route: about $(human "$need") needed, $(human "$free") free. Cut the clip with -S / -E."
    rm -rf -- "$ENH_D"; ENH_D=""; add_result "$name" "$(human "$in_sz")" "-" "-" "-" "SKIPPED (no space for AI)" "$src" ""; return 0
  fi
  info "  Step 1/3: taking the pictures out ($nfr) - this needs disk space: about $(( nfr * EN_W * EN_H / 400000 )) MB ..."
  UI_DIR=$ENH_D/in; UI_TOTAL=$nfr
  ui_task "taking pictures out" "$LOG" _pct_count ffmpeg -nostdin -v error -y "${IN_OPTS[@]}" -i "$src" -map 0:v:0 -vf "${EN_PRE:-null},setpts=N/(30*TB)" "${FPSMODE_OPT[@]}" "${ENCTB_OPT[@]}" "$ENH_D/in/%08d.png" || rc=1
  if (( rc == 0 )); then
    local t1 t2 est ans
    mkdir -p "$ENH_D/p_in" "$ENH_D/p_out"; cp -f -- "$ENH_D/in/00000001.png" "$ENH_D/p_in/"
    t1=$(date +%s.%N); enh_ai_run "$ENH_D/p_in" "$ENH_D/p_out" "$EN_SF" || rc=1; t2=$(date +%s.%N)
    est=$(awk -v a="$t1" -v b="$t2" -v n="$nfr" 'BEGIN{ printf "%d", (b - a) * n }')
    rm -rf -- "$ENH_D/p_in" "$ENH_D/p_out"
    if (( rc == 0 )); then
      info "  One picture took about $(awk -v a="$t1" -v b="$t2" 'BEGIN{ printf "%.1f", b - a }') s  ->  about $(( est / 60 + 1 )) min for all $nfr pictures (and about $(( nfr * EN_W * EN_H * 16 / 1000000 )) MB of temporary space)."
      if (( est > ENH_AI_MAXMIN * 60 )); then
        warn "  That is longer than the limit of $ENH_AI_MAXMIN min (--enhance-ai-limit). Cut the clip with -S / -E, or use the lite model, or the classic engine."
        rm -rf -- "$ENH_D"; ENH_D=""; add_result "$name" "$(human "$in_sz")" "-" "-" "-" "SKIPPED (AI too slow here)" "$src" ""; return 0
      fi
      if (( est > 600 && ! AUTO )) && is_tty; then ans=$(ask "Continue? (y/n)" "y"); [[ ${ans,,} == y* ]] || { rm -rf -- "$ENH_D"; ENH_D=""; return 0; }; fi
      info "  Step 2/3: the AI works (this is the slow part) ..."
      enh_ai_run "$ENH_D/in" "$ENH_D/out" "$EN_SF" || rc=1
    fi
  fi
  (( rc == 0 )) && [[ -s $ENH_D/out/00000001.png ]] || rc=1
  if (( rc == 0 )); then
    info "  Step 3/3: putting the video together ..."
    dir=${OUTDIR:-$(dirname -- "$src")}; mkdir -p "$dir"; dst=$(unique_file "$dir" "${base}_enhanced" mp4)
    vf=$(awk -v w="$EN_OUTW" -v h="$EN_OUTH" 'BEGIN{ printf "scale=%d:%d:flags=lanczos+accurate_rnd+full_chroma_int", w, h }')
    for x in "$EN_DET" "$EN_TONE" "$EN_GRAINF"; do [[ -n $x ]] && vf+=",$x"; done
    vf+=",format=yuv420p"
    local -a aa=(-c:a copy)
    case $SRC_ACODEC in ""|aac|mp3|ac3|eac3|alac|opus) ;; *) aa=(-c:a aac -b:a 192k);; esac
    run_ffmpeg "building video" 1 1 -framerate "$fps" -i "$ENH_D/out/%08d.png" "${IN_OPTS[@]}" -i "$src" -map 0:v:0 -map "1:a?" -vf "$vf" \
      -c:v libx264 -crf "$CRF" -preset "$SPEED" "${aa[@]}" -shortest -movflags +faststart "$dst" || rc=1
  fi
  rm -rf -- "$ENH_D"; ENH_D=""
  if (( rc != 0 )) || [[ ! -s $dst ]]; then
    err "  The AI route failed for $name (see the log)."; [[ -n $dst ]] && rm -f -- "$dst"
    add_result "$name" "$(human "$in_sz")" "-" "-" "-" "FAILED (AI)" "$src" ""; tally fail; return 1
  fi
  out_sz=$(fsize "$dst")
  ok "$(basename -- "$dst")  $(human "$in_sz") -> $(human "$out_sz")   ${EN_OUTW}x${EN_OUTH}"
  add_result "$name" "$(human "$in_sz")" "$(human "$out_sz")" "${EN_OUTW}x${EN_OUTH}" "$(fmt_time $(( SECONDS - t0 )))" "OK" "$src" "$dst"
  tally ok "$in_sz" "$out_sz"
  return 0
}
enh_is_image() {   # $1 path
  local e=${1##*.}; e=${e,,}
  case $e in jpg|jpeg|png|webp|bmp|tif|tiff|gif) [[ $e == gif ]] && return 1; return 0;; esac
  return 1
}
enh_run() {   # the files on the command line: pictures one by one, videos through the encoder (or the AI route)
  local f imgs=() vids=() n i=0 useai=0
  for f in "$@"; do if enh_is_image "$f"; then imgs+=("$f"); else vids+=("$f"); fi; done
  mkdir -p "$CONF_DIR"; : > "$LOG"
  RESULTS=(); N_OK=0; N_FAIL=0; TOTAL_IN=0; TOTAL_OUT=0; BATCH_T0=$SECONDS
  detect_ff_caps
  [[ $ENH_PRESET == ai && $ENH_ENGINE == auto ]] && ENH_ENGINE=ai
  if [[ $ENH_ENGINE == ai ]] && (( ! ENH_ANALYZE_ONLY )) && ! enh_ai_find; then
    ai_ensure && enh_ai_find || { err "The AI engine is not available."; return 1; }
  fi
  if (( ${#imgs[@]} )); then
    n=${#imgs[@]}
    for f in "${imgs[@]}"; do i=$(( i + 1 )); printf '\n%s[%d/%d] %s%s\n' "$C_B" "$i" "$n" "$(trunc "$(basename -- "$f")")" "$C_0"; enh_image_one "$f"; done
  fi
  if (( ${#vids[@]} )); then
    if [[ $ENH_ENGINE == ai || $ENH_ENGINE == auto ]] && enh_ai_find && [[ $ENH_SCALE != none ]] && [[ $ENH_PRESET != clean && $ENH_PRESET != crisp ]]; then useai=1; fi
    if [[ $ENH_ENGINE == ai ]] && (( ! useai )); then err "--enhance-engine ai: no AI upscaler found (realesrgan-ncnn-vulkan, realsr-ncnn-vulkan, waifu2x-ncnn-vulkan) and no --enhance-ai-cmd."; return 1; fi
    if (( useai && ! ENH_ANALYZE_ONLY )); then
      n=${#vids[@]}; i=0
      for f in "${vids[@]}"; do i=$(( i + 1 )); printf '\n%s[%d/%d] %s%s\n' "$C_B" "$i" "$n" "$(trunc "$(basename -- "$f")")" "$C_0"; enh_ai_video "$f"; done
    else
      SELECTED=("${vids[@]}")
      if (( ENH_ANALYZE_ONLY )); then
        for f in "${vids[@]}"; do printf '\n%s== %s ==%s\n' "$C_B" "$(basename -- "$f")" "$C_0"; probe "$f" && { EDUR=$DUR; ENH_MODE=1; enh_prepare "$f"; }; done
        return 0
      fi
      run_batch; return $?
    fi
  fi
  print_summary
  (( N_FAIL == 0 ))
}
enh_tool_one() {   # menu tool: one picture or video with questions
  local sv_eng sv_am src t sv_m sv_p sv_l sv_s sv_x sv_c sv_q sv_sp sv_h sv_f sv_a sv_t sv_pn sv_par sv_sub sv_ac sv_dn sv_n sv_sel
  pick_target || return 1; src=$PICK_RESULT
  echo " 1) auto      - looks at it and fixes only what it needs (recommended)"
  echo " 2) restore   - old / low-quality / compressed material: stronger clean-up"
  echo " 3) upscale   - make it bigger (2x) and sharp"
  echo " 4) crisp     - more detail and clarity"
  echo " 5) clean     - only remove noise and block artefacts, nothing else"
  echo " 6) AI        - Real-ESRGAN (open source AI; downloads and builds itself the first time)"
  t=${ENH_TOOL_MODE:-$(ask "Which mode" "1")}
  sv_m=$ENH_MODE; sv_p=$ENH_PRESET; sv_l=$ENH_LEVEL; sv_s=$ENH_SCALE
  sv_c=$CODEC; sv_q=$CRF; sv_sp=$SPEED; sv_h=$HEIGHT; sv_f=$FPS; sv_a=$AUDIO; sv_t=$TARGET_MB; sv_x=$SUFFIX; sv_pn=$PRESET_NAME; sv_par=$PARALLEL_JOBS
  sv_sub=$SUB_MODE; sv_ac=$AUTOCROP; sv_dn=$DENOISE; sv_sel=("${SELECTED[@]}")
  sv_eng=$ENH_ENGINE; sv_am=$AI_MODEL
  case $t in 2) ENH_PRESET=restore;; 3) ENH_PRESET=upscale;; 4) ENH_PRESET=crisp;; 5) ENH_PRESET=clean;; 6) ENH_PRESET=ai; ENH_ENGINE=ai
    echo " Model:  1) lite (fast)   2) standard (best quality, slow)   3) art (drawings / anime)"
    local md=1; [[ $AI_MODEL == standard ]] && md=2; [[ $AI_MODEL == art ]] && md=3
    case $(ask "Which model" "$md") in 2) AI_MODEL=standard;; 3) AI_MODEL=art;; *) AI_MODEL=lite;; esac;; *) ENH_PRESET=auto;; esac
  [[ $ENH_PRESET == auto || $ENH_PRESET == restore ]] && { t=$(ask "Enlarge it?  (auto / none / 2x / 3x / 4x / 1080p / 2160p)" "auto"); ENH_SCALE=${t:-auto}; [[ $ENH_SCALE == auto ]] && ENH_SCALE=""; }
  enh_defaults; PARALLEL_JOBS=1; ENH_MODE=1
  enh_run "$src"; sv_n=$?
  ENH_MODE=$sv_m; ENH_PRESET=$sv_p; ENH_LEVEL=$sv_l; ENH_SCALE=$sv_s; ENH_ENGINE=$sv_eng; AI_MODEL=$sv_am
  CODEC=$sv_c; CRF=$sv_q; SPEED=$sv_sp; HEIGHT=$sv_h; FPS=$sv_f; AUDIO=$sv_a; TARGET_MB=$sv_t; SUFFIX=$sv_x; PRESET_NAME=$sv_pn; PARALLEL_JOBS=$sv_par
  SUB_MODE=$sv_sub; AUTOCROP=$sv_ac; DENOISE=$sv_dn; SELECTED=("${sv_sel[@]}")
  return $sv_n
}

# ================================================================ SELF-TEST (v3.3)
# vc --selftest [full]   Tests vc on THIS phone with tiny synthetic files (nothing of yours is touched;
# its own temporary home/config is used). Quick = core features (~1 min), full = also parallel +
# screen-rotation signal, repair lab and the installer logic.
SELF=$(readlink -f -- "${BASH_SOURCE[0]:-$0}" 2>/dev/null)
# Every test command gets NO input (</dev/null) and a time limit: a question can never wait for a key.
_stv()  { local t=(); tool_have timeout && t=(timeout -k 5 "${ST_TMO:-300}"); "${t[@]}" env HOME="$ST_H" XDG_CONFIG_HOME="$ST_C" TERM="${TERM:-xterm}" bash "$SELF" "$@" </dev/null; }
_stv2() { local t=(); tool_have timeout && t=(timeout -k 5 "${ST_TMO:-300}"); "${t[@]}" env HOME="$ST_H" XDG_CONFIG_HOME="$ST_C2" TERM="${TERM:-xterm}" bash "$SELF" "$@" </dev/null; }
ST_NOTE=""
_st() {   # _st "name" function [args]  (function returns 0 = pass, 99 = skipped, else fail). Every test has its own time limit (ST_EACH seconds, default 420).
  local name=$1 s=$SECONDS rc pid dog lim=${ST_EACH:-420}
  shift
  ST_NOTE=""; rm -f -- "$ST_LOG.note"
  # job control makes every background job a process group of its own: on a timeout the WHOLE group (ffmpeg and anything it started) is stopped
  set -m
  ( JOURNAL=""; { echo "=== $name"; "$@"; rc=$?; printf '%s' "$ST_NOTE" > "$ST_LOG.note"; exit "$rc"; } >>"$ST_LOG" 2>&1 </dev/null ) 2>/dev/null &
  pid=$!
  ( sleep "$lim"; kill -TERM -- "-$pid" 2>/dev/null; sleep 2; kill -KILL -- "-$pid" 2>/dev/null ) >/dev/null 2>&1 &
  dog=$!
  set +m
  if [[ -t 1 ]]; then
    while kill -0 "$pid" 2>/dev/null; do ui_mmss $(( SECONDS - s )); ui_line "$name" "" "$UI_T"; sleep 0.2; done
    printf '\r\033[K'
  fi
  wait_pid "$pid"; rc=$?
  printf '  %-44s ' "$name"
  kill -TERM -- "-$dog" 2>/dev/null; kill "$dog" 2>/dev/null; wait "$dog" 2>/dev/null
  kill -KILL -- "-$pid" 2>/dev/null          # anything the test left behind
  [[ -s $ST_LOG.note ]] && ST_NOTE=$(<"$ST_LOG.note")
  (( rc == 143 || rc == 137 )) && { ST_NOTE="stopped after ${lim}s"; echo "TIMEOUT after ${lim}s: $name" >> "$ST_LOG"; }
  case $rc in
    0)  printf '%sPASS%s  %ds%s\n' "$C_G" "$C_0" $(( SECONDS - s )) "${ST_NOTE:+   ($ST_NOTE)}"; ST_OK=$(( ST_OK + 1 ));;
    99) printf '%sskip%s\n' "$C_Y" "$C_0"; ST_SKIP=$(( ST_SKIP + 1 ));;
    *)  printf '%sFAIL%s  %ds%s\n' "$C_R" "$C_0" $(( SECONDS - s )) "${ST_NOTE:+   ($ST_NOTE)}"; ST_BAD=$(( ST_BAD + 1 )); ST_FAILED+=("$name");;
  esac
}
_stc_syntax()  { bash -n "$SELF"; }
_stc_funcs()   {
  local f miss=0
  for f in "${W6W_REQUIRED[@]}" compress_file repair_file quickfix_file run_batch par_batch queue_run find_videos extract_frames \
           preset_race repair_lab setup_run auto_tune probe diag_probe build_vf build_venc build_aenc selftest \
           have_filter ai_install ai_ensure ai_get_model ai_status enh_analyze enh_plan enh_prepare enh_image_one enh_run fs_prepare fs_install fs_detect fs_track_run fs_awk_write fs_make_preview logo_caps logo_detect_core logo_detect_fixed logo_detect_moving logo_present logo_ncc_scan logo_edge_find logo_pattern_ncc logo_autorefine logo_regions logo_graph \
           logo_make_preview logo_edit_one logo_refine logo_prepare logo_install \
           sub_embed_soft sub_embed_core sub_inspect sub_text_utf8 sub_stage_text sub_is_utf8 sub_cp_to_utf8 sub_cp_table sub_awk_ok sub_has_iconv sub_lang_norm mkv_sub_copy_args free_bytes; do
    declare -F "$f" >/dev/null || { echo "MISSING function: $f"; miss=1; }
  done
  (( miss == 0 ))
}
_stc_tools()   { tool_have ffmpeg && tool_have ffprobe && tool_have awk && tool_have find; }
_stc_media()   {
  ffmpeg -nostdin -v error -y -f lavfi -i testsrc2=size=320x240:rate=25:duration=3 -f lavfi -i sine=frequency=440:sample_rate=44100:duration=3 \
    -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac -shortest "$ST_S/v.mp4" || return 1
  ffmpeg -nostdin -v error -y -f lavfi -i testsrc2=size=160x120:duration=1 -frames:v 1 "$ST_S/img.png" || return 1
  printf '1\n00:00:00,500 --> 00:00:01,500\nHello\n' > "$ST_S/v.srt"
  printf 'plain text\nسلام\n' > "$ST_S/note.txt"; printf '#!/bin/sh\necho ok\n' > "$ST_S/run.sh"
  head -c 30000 /dev/urandom > "$ST_S/blob.bin"
}
_stc_compress() {   # $1 container
  [[ $1 == webm ]] && ! have_enc libvpx-vp9 && return 99
  _stv -y -p fast --format "$1" -o "$ST_O/c_$1" "$ST_S/v.mp4" || return 1
  local f d
  f=$(ls "$ST_O/c_$1"/v_compressed.* 2>/dev/null | head -n1); [[ -s $f ]] || { echo "no output"; return 1; }
  d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$f" | head -n1)
  awk -v d="$d" 'BEGIN{ exit !(d > 2.4 && d < 3.7) }'
}
_stc_frames() {
  _stv --frames "$ST_S/v.mp4" -S 0 -E 1 --frame-format png -o "$ST_O/fr" || return 1
  local n want
  n=$(ls "$ST_O"/fr/*/frame_*.png 2>/dev/null | wc -l)
  want=$(ffprobe -v error -select_streams v:0 -show_entries frame=pts_time -of csv=p=0 "$ST_S/v.mp4" | awk -F, '$1>=0 && $1<1' | wc -l)
  echo "frames written: $n, frames in range: $want"
  (( n == want && n > 0 ))
}
_stc_logo()    {
  have_filter removelogo && have_filter tmedian && have_filter alphamerge && have_filter movie && have_filter geq || return 99
  local c="$ST_S/lg_clean.mp4" l="$ST_S/lg_logo.mp4" out v
  # a smooth, slowly moving, slightly grainy picture + a fixed "logo" (square + two bars, 100 % white)
  ffmpeg -nostdin -v error -y -f lavfi -i "color=c=gray:s=640x360:r=25:d=6,format=yuv420p,geq=lum='128+70*sin(X/90+T*0.9)+30*sin(Y/40-T*1.3)':cb='128+40*sin(Y/70-T*0.7)':cr='128+40*sin((X+Y)/120+T)',noise=alls=2:allf=t" \
    -c:v libx264 -crf 8 -preset ultrafast -pix_fmt yuv420p "$c" || return 1
  ffmpeg -nostdin -v error -y -i "$c" -vf "drawbox=x=470:y=24:w=26:h=26:color=white:t=fill,drawbox=x=506:y=26:w=100:h=6:color=white:t=fill,drawbox=x=506:y=38:w=100:h=6:color=white:t=fill" \
    -c:v libx264 -crf 8 -preset ultrafast -pix_fmt yuv420p "$l" || return 1
  _stv --delogo -y -o "$ST_O/lg" "$l" || return 1
  out=$ST_O/lg/lg_logo_nologo.mp4
  [[ -s $out ]] || { echo "no output file"; return 1; }
  v=$(ffmpeg -nostdin -v info -i "$out" -i "$c" -filter_complex "[0:v]crop=170:44:458:20[a];[1:v]crop=170:44:458:20[b];[a][b]ssim" -f null - 2>&1 | grep -o 'All:[0-9.]*' | tail -n1)
  v=${v#All:}; ST_NOTE="SSIM $v"
  echo "similarity of the logo area to the logo-free original (SSIM): $v"
  awk -v s="${v:-0}" 'BEGIN{ exit !(s >= 0.90) }'
}
_stc_subs_mkv() {   # a Windows-1256 Persian .srt into an MKV that already has FLAC audio + an ASS track: nothing may be lost, the text must arrive as UTF-8
  local m="$ST_S/sm.mkv" o="$ST_S/sm_subbed.mkv" t
  printf '[Script Info]\nScriptType: v4.00+\n\n[V4+ Styles]\nFormat: Name, Fontname, Fontsize, PrimaryColour\nStyle: Default,Arial,28,&H00FFFFFF\n\n[Events]\nFormat: Layer, Start, End, Style, Text\nDialogue: 0,0:00:00.50,0:00:02.00,Default,test\n' > "$ST_S/sm.ass"
  printf '1\r\n00:00:00,500 --> 00:00:01,500\r\n\323\341\307\343\r\n\r\n' > "$ST_S/sm.srt"      # the word "salam" in Windows-1256 (not valid UTF-8)
  ffmpeg -nostdin -v error -y -i "$ST_S/v.mp4" -i "$ST_S/sm.ass" -map 0:v -map 0:a -map 1:s -c:v copy -c:a flac -c:s ass \
    -metadata:s:s:0 language=eng "$m" || { echo "cannot build the test MKV"; return 1; }
  rm -f -- "$o"
  SUB_FILE="$ST_S/sm.srt" SUB_LANG=fa sub_embed_soft "$m" || { echo "embedding failed: $(tail -n 3 "$LOG" 2>/dev/null | tr '\n' ' ')"; return 1; }
  [[ -s $o ]] || { echo "no output file"; return 1; }
  [[ $(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name -of csv=p=0 "$o") == flac ]] || { echo "the FLAC audio was re-encoded"; return 1; }
  t=$(ffprobe -v error -select_streams s -show_entries stream=codec_name -of csv=p=0 "$o" | tr '\n' ,)
  [[ $t == ass,subrip, ]] || { echo "subtitle tracks are: $t (expected ass,subrip,)"; return 1; }
  t=$(ffmpeg -nostdin -v error -i "$o" -map 0:s:1 -f srt - 2>/dev/null | od -An -v -tx1 | tr -d ' \n')
  [[ $t == *d8b3d984d8a7d985* ]] || { echo "the Persian text did not arrive as UTF-8"; return 1; }
  return 0
}
_stc_sub_encodings() {   # Persian / Russian / Turkish legacy subtitle encodings and UTF-8 detection - all without iconv
  local d="$ST_S/enc" t
  mkdir -p "$d"
  printf '1\r\n00:00:00,500 --> 00:00:01,500\r\n\323\341\307\343\r\n\r\n' > "$d/fa.srt"                    # Windows-1256: salam
  printf '1\r\n00:00:00,500 --> 00:00:01,500\r\n\317\360\350\342\345\362\r\n\r\n' > "$d/ru.srt"          # Windows-1251: privet
  printf '1\r\n00:00:00,500 --> 00:00:01,500\r\n\376\r\n\r\n' > "$d/tr.srt"                              # Windows-1254: s-cedilla
  printf '1\n00:00:00,500 --> 00:00:01,500\n\330\263\331\204\330\247\331\205\n\n' > "$d/ok.srt"      # already UTF-8
  sub_is_utf8 "$d/ok.srt"  || { echo "valid UTF-8 was not recognised"; return 1; }
  sub_is_utf8 "$d/fa.srt" && { echo "Windows-1256 text was taken for UTF-8"; return 1; }
  sub_text_utf8 "$d/fa.srt" "$d/fa.out.srt" fa || { echo "fa: $SUB_ERR"; return 1; }
  t=$(od -An -v -tx1 "$d/fa.out.srt" | tr -d ' \n'); [[ $t == *d8b3d984d8a7d985* ]] || { echo "Persian text is wrong after conversion"; return 1; }
  sub_text_utf8 "$d/ru.srt" "$d/ru.out.srt" ru || { echo "ru: $SUB_ERR"; return 1; }
  t=$(od -An -v -tx1 "$d/ru.out.srt" | tr -d ' \n'); [[ $t == *d09fd180d0b8d0b2d0b5d182* ]] || { echo "Russian text is wrong after conversion"; return 1; }
  sub_text_utf8 "$d/tr.srt" "$d/tr.out.srt" tr || { echo "tr: $SUB_ERR"; return 1; }
  t=$(od -An -v -tx1 "$d/tr.out.srt" | tr -d ' \n'); [[ $t == *c59f* ]] || { echo "Turkish text is wrong after conversion"; return 1; }
  return 0
}
_stc_frame() {   # a TV filmed by a shaking camera: "isolate" must make the screen stand still, "crop" must give the straight screen
  have_filter perspective && have_filter alphamerge && have_filter lutyuv && have_filter blend && have_filter gblur && have_filter geq && have_filter tblend && have_filter signalstats || return 99
  local d=$ST_O/fs v="$ST_S/fs_tv.mp4" a b ra rb o q="125,60 350,48 362,205 120,192" pw ex i
  mkdir -p "$d" || return 1
  # a steady "screen picture" (static texture, 20 px dark bezel), put on a quad with perspective, then the whole scene shaken
  pw="perspective=x0=125:y0=60:x1=350:y1=48:x2=120:y2=192:x3=362:y3=205:sense=destination:interpolation=cubic"
  ex() {   # x|y corner-x corner-y -> a shaking expression of the picture counter (in)
    local ang="(0.012*sin(2*PI*1.3*in/25+0.5)+0.007*sin(2*PI*3.7*in/25+1.1))"
    local dx="(6*sin(2*PI*0.7*in/25)+4*sin(2*PI*2.9*in/25+0.3)+2*sin(2*PI*6.1*in/25))" dy="(5*sin(2*PI*0.9*in/25+1)+3*sin(2*PI*3.3*in/25)+1.5*sin(2*PI*8.3*in/25))"
    if [[ $1 == x ]]; then printf '%s' "240+cos($ang)*($2-240)-sin($ang)*($3-135)+$dx"; else printf '%s' "135+sin($ang)*($2-240)+cos($ang)*($3-135)+$dy"; fi
  }
  local sh="perspective=x0='$(ex x 0 0)':y0='$(ex y 0 0)':x1='$(ex x 480 0)':y1='$(ex y 480 0)':x2='$(ex x 0 270)':y2='$(ex y 0 270)':x3='$(ex x 480 270)':y3='$(ex y 480 270)':sense=destination:eval=frame:interpolation=cubic"
  ffmpeg -nostdin -v error -y -f lavfi -i "color=c=gray:s=300x160:r=25:d=4,format=yuv420p,geq=lum='128+70*sin(X/9)*sin(Y/7)+30*sin(X/40)':cb='128+50*sin(Y/20)':cr='128+50*sin(X/25)',pad=340:200:20:20:color=0x161616" \
    -c:v libx264 -crf 8 -preset ultrafast -pix_fmt yuv420p "$d/panel.mp4" || return 1
  ffmpeg -nostdin -v error -y -f lavfi -i "color=c=gray:s=480x270:r=25:d=4,format=yuv420p,geq=lum='170+25*sin(X/130+Y/200)+(random(0)-0.5)*8':cb=124:cr=134" -i "$d/panel.mp4" \
    -filter_complex "[1:v]scale=480:270:flags=bicubic,$pw[tv];color=c=white:s=480x270:r=25:d=4,format=gray,drawbox=x=0:y=0:w=iw:h=ih:color=black:t=1,$pw[m];[0:v][tv][m]maskedmerge,$sh,format=yuv420p" \
    -c:v libx264 -crf 8 -preset ultrafast -pix_fmt yuv420p "$v" || return 1
  _stv --frame-stab isolate -y -o "$d" "$v" || return 1
  o=$d/fs_tv_stab.mp4
  [[ -s $o ]] || { echo "no output file"; return 1; }
  # how much does the picture change from one frame to the next, in the middle of the screen? (the texture is static, so all change = shake)
  local m='crop=100:50:190:105,format=gray,tblend=all_mode=difference,signalstats,metadata=print:file=-'
  ra=$(ffmpeg -nostdin -v error -i "$v" -vf "$m" -f null - 2>/dev/null | awk -F= '/YAVG/ { s += $2; n++ } END { if (n) printf "%.2f", s / n; else print 0 }')
  rb=$(ffmpeg -nostdin -v error -i "$o" -vf "$m" -f null - 2>/dev/null | awk -F= '/YAVG/ { s += $2; n++ } END { if (n) printf "%.2f", s / n; else print 0 }')
  ST_NOTE="change per frame $ra -> $rb"
  echo "the middle of the screen changes from frame to frame by: shaky $ra  ->  isolated $rb"
  awk -v a="$ra" -v b="$rb" 'BEGIN{ exit !(a > 1 && b < a * 0.5) }' || return 1
  _stv --frame-stab crop -y -o "$d/c" "$v" || return 1
  [[ -s $d/c/fs_tv_stab.mp4 ]] || { echo "no crop output"; return 1; }
  q=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$d/c/fs_tv_stab.mp4")
  echo "crop result size: $q"
  [[ $q =~ ^[0-9]+,[0-9]+$ ]]
}
_stc_enhance() {   # a damaged picture and a damaged video go through the enhancer: right size, and not worse than a plain enlargement
  have_filter cas && have_filter dctdnoiz && have_filter hqdn3d && have_filter deblock && have_filter signalstats && have_filter unsharp || return 99
  local d=$ST_O/en hr="$ST_O/en/hr.png" lr="$ST_O/en/lr.jpg" o w h a b
  mkdir -p "$d" || return 1
  # a detailed original, then a half-size, noisy, jpeg-compressed copy of it
  ffmpeg -nostdin -v error -y -f lavfi -i "mandelbrot=s=640x360:end_scale=0.3,format=rgb24" -frames:v 1 "$hr" || return 1
  ffmpeg -nostdin -v error -y -i "$hr" -vf "scale=320:180:flags=area,noise=alls=6:allf=t+u" -q:v 8 "$lr" || return 1
  _stv --enhance --enhance-scale 2x --enhance-format png -y -o "$d/o" "$lr" || { echo "the enhancer failed on the picture"; return 1; }
  o=$d/o/lr_enhanced.png
  [[ -s $o ]] || { echo "no output picture"; return 1; }
  read -r w h < <(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$o" | tr ',' ' ')
  [[ $w == 640 && $h == 360 ]] || { echo "wrong size ${w}x${h}"; return 1; }
  ffmpeg -nostdin -v error -y -i "$lr" -vf "scale=640:360:flags=lanczos" "$d/plain.png" || return 1
  a=$(ffmpeg -nostdin -i "$o" -i "$hr" -lavfi "[0:v]format=gbrp[x];[1:v]format=gbrp[y];[x][y]ssim" -f null - 2>&1 | grep -o "All:[0-9.]*" | tail -1); a=${a#All:}
  b=$(ffmpeg -nostdin -i "$d/plain.png" -i "$hr" -lavfi "[0:v]format=gbrp[x];[1:v]format=gbrp[y];[x][y]ssim" -f null - 2>&1 | grep -o "All:[0-9.]*" | tail -1); b=${b#All:}
  ST_NOTE="SSIM enhanced $a  plain $b"
  echo "picture: SSIM against the original - enhancer $a, plain enlargement $b"
  awk -v a="$a" -v b="$b" 'BEGIN{ exit !(a + 0.015 >= b) }' || return 1
  # a small noisy video
  ffmpeg -nostdin -v error -y -f lavfi -i "mandelbrot=s=320x180:r=25:end_scale=0.4,format=yuv420p,noise=alls=8:allf=t+u" -t 2 -c:v libx264 -crf 24 -preset ultrafast "$d/v.mp4" || return 1
  _stv --enhance --enhance-scale 2x -y -o "$d/ov" "$d/v.mp4" || { echo "the enhancer failed on the video"; return 1; }
  [[ -s $d/ov/v_enhanced.mp4 ]] || { echo "no output video"; return 1; }
  read -r w h < <(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$d/ov/v_enhanced.mp4" | tr ',' ' ')
  echo "video: ${w}x${h}"
  [[ $w == 640 && $h == 360 ]]
}
_stc_logo_moving() {
  have_filter removelogo && have_filter tmedian && have_filter alphamerge && have_filter movie && have_filter geq || return 99
  local c="$ST_S/mv_clean.mp4" l="$ST_S/mv_logo.mp4" out r f key on
  ffmpeg -nostdin -v error -y -f lavfi -i "color=c=gray:s=480x270:r=15:d=15,format=yuv420p,geq=lum='128+60*sin(X/70+T*0.9)+25*sin(Y/30-T*1.3)+(random(0)-0.5)*8':cb='128+30*sin(Y/50-T*0.7)':cr='128+30*sin((X+Y)/90+T)'" \
    -c:v libx264 -crf 10 -preset ultrafast -pix_fmt yuv420p "$c" || return 1
  # the same "logo" (square + two bars) hops: top-right 0-5 s, bottom-left 5-10 s, top-left 10-15 s
  local d="" x y a b
  for spec in "340 16 0 5" "16 220 5 10" "16 16 10 15"; do
    read -r x y a b <<<"$spec"
    d+="${d:+,}drawbox=x=$x:y=$y:w=22:h=22:color=white:t=fill:enable='between(t,$a,$b)',drawbox=x=$(( x + 30 )):y=$(( y + 2 )):w=80:h=5:color=white:t=fill:enable='between(t,$a,$b)',drawbox=x=$(( x + 30 )):y=$(( y + 12 )):w=80:h=5:color=white:t=fill:enable='between(t,$a,$b)'"
  done
  ffmpeg -nostdin -v error -y -i "$c" -vf "$d" -c:v libx264 -crf 10 -preset ultrafast -pix_fmt yuv420p "$l" || return 1
  _stv --delogo --logo-mode moving --logo-window 3 -y -o "$ST_O/mv" "$l" || return 1
  out=$ST_O/mv/mv_logo_nologo.mp4
  [[ -s $out ]] || { echo "no output file"; return 1; }
  ok=1; local worst=1
  for key in "340 16 0 5" "16 220 5 10" "16 16 10 15"; do
    read -r x y a b <<<"$key"
    ffmpeg -nostdin -v error -y -i "$out" -i "$c" -filter_complex "[0:v]crop=122:30:$(( x - 4 )):$(( y - 4 ))[p];[1:v]crop=122:30:$(( x - 4 )):$(( y - 4 ))[q];[p][q]ssim=stats_file=$ST_O/mv/s_$x.txt" -f null - 2>/dev/null
    r=$(awk -v a="$a" -v b="$b" -v fps=15 '{ if (match($0, /n:[0-9]+/)) { n = substr($0, RSTART + 2, RLENGTH - 2) + 0; t = n / fps
          if (t >= (a == 0 ? 0 : a + 0.4) && t < (b == 15 ? 15 : b - 0.4) && match($0, /All:[0-9.]+/)) { s += substr($0, RSTART + 4, RLENGTH - 4); c++ } } } END { if (c) printf "%.3f", s / c; else print 0 }' "$ST_O/mv/s_$x.txt")
    echo "place x=$x (on $a-${b}s): SSIM while the logo was there = $r"
    awk -v r="$r" -v w="$worst" 'BEGIN{ exit !(r + 0 < w + 0) }' && worst=$r
    awk -v r="$r" 'BEGIN{ exit !(r + 0 >= 0.85) }' || ok=0
  done
  ST_NOTE="3 places, worst SSIM $worst"
  (( ok ))
}
_stc_awk() {   # the built-in awk programs load and run (a name clash once broke the whole frame tracker)
  local d="$ST_O/awk" o rc
  mkdir -p "$d"; fs_awk_write "$d"
  awk 'BEGIN{ for (y = 0; y < 36; y++) { l = ""; for (x = 0; x < 64; x++) l = l "100 "; print l } }' > "$d/in.txt"
  o=$(awk -v AW=64 -v AH=36 -v MODE=detect -f "$d/fs_track.awk" "$d/in.txt"); rc=$?
  echo "tracker: rc=$rc $o"; [[ $o == "Q none" ]] || return 1
  printf 'T %d 100 60 300 60 300 200 100 200 1\n' 0 1 2 | awk -v SX=1 -v SY=1 -v W=480 -v H=270 -v FPS=25 -v MODE=crop -v BG=black -v SMOOTH=0 -v INSET=0 -v MARGIN= -v ASPECT= -v INFO="$d/info.txt" -f "$d/fs_paths.awk" | grep -q perspective
}
_stc_frame_modes() {   # the other frame modes on the same shaking TV
  local v="$ST_S/fs_tv.mp4" m d="$ST_O/fsm"
  [[ -s $v ]] || return 99
  for m in lock inplace global; do _stv --frame-stab "$m" -y -o "$d/$m" "$v" || { echo "mode $m failed"; return 1; }; [[ -s $d/$m/fs_tv_stab.mp4 ]] || return 1; done
  have_enc libvpx-vp9 || return 0
  _stv --frame-stab isolate --frame-bg alpha -y -o "$d/a" "$v" || return 1
  [[ -s $d/a/fs_tv_stab.webm ]]
}
_stw_craft() {   # $1 out  $2 format flag (01 = old 8-byte salt, 03 = new)  $3 manifest line -> a .w6w with password "pw"
  local d="$ST_O/craft" sl=8
  rm -rf -- "$d"; mkdir -p "$d"; [[ $2 == 03 ]] && sl=16
  printf 'W6W-MANIFEST 1\ncreated=x\ncomment=\ncount=1\n%s\n' "$3" > "$d/W6W.MANIFEST"; echo hi > "$d/e001"
  ( W6W_SECRET=pw; salt=$(w6w_hex_rand "$sl"); iv=$(w6w_hex_rand 16); w6w_derive "$salt" 600000 || exit 1
    { printf 'W6W1P'; w6w_hex2bin "$2"; printf '\0\0'; w6w_hex2bin "$salt"; w6w_hex2bin "$iv"; } > "$1"
    ( cd "$d" && tar -cf - W6W.MANIFEST e001 ) | openssl enc -aes-256-cbc -K "$W6W_KEY" -iv "$iv" >> "$1"
    w6w_hex2bin "$(openssl dgst -sha256 -mac HMAC -macopt "hexkey:$W6W_MK" -binary < "$1" | od -An -v -tx1 | tr -d ' \n')" >> "$1" )
}
_stc_w6w_legacy() {
  _stw_need || return 99
  _stw_craft "$ST_O/old.w6w" 01 'E|1|text|txt|raw|3|0|0|0||old.txt' || return 1
  W6W_PASSWORD=pw _stv --w6w extract "$ST_O/old.w6w" -o "$ST_O/oldx" || return 1
  [[ $(cat "$ST_O/oldx/old.txt") == hi ]]
}
_stc_w6w_hostile() {   # manifests that try to run a command must be refused and run nothing
  _stw_need || return 99
  local line mark="$ST_O/PWNED"
  for line in "E|a[\$(touch $mark)]|text|txt|raw|3|0|0|0||x" "E|1|text|txt|raw|3|0|a[\$(touch $mark)]|0||x" "E|1|text|txt|raw|a[\$(touch $mark)]|0|0|0||x"; do
    _stw_craft "$ST_O/evil.w6w" 03 "$line" || return 1
    if W6W_PASSWORD=pw _stv --w6w info "$ST_O/evil.w6w"; then echo "accepted: $line"; return 1; fi
    W6W_PASSWORD=pw _stv --w6w convert "$ST_O/evil.w6w" -o "$ST_O/evx" && return 1
    [[ -e $mark ]] && { echo "A COMMAND RAN"; return 1; }
  done
  return 0
}
_stc_ai() {   # [$1 model] - a REAL run of the installed AI engine (no argument: every installed model; skip when none)
  local m n=0 d="$ST_O/ai" w
  ai_has_engine || { [[ -n ${1:-} ]] && return 1; return 99; }
  for m in ${1:-lite standard art}; do
    ai_has_model "$m" || { [[ -n ${1:-} ]] && return 1; continue; }
    mkdir -p "$d/$m/in"
    ffmpeg -nostdin -v error -y -f lavfi -i testsrc2=size=64x48 -frames:v 1 "$d/$m/in/p.png" || return 1
    AI_MODEL=$m; EN_AI_KIND=vcsr; enh_ai_run "$d/$m/in" "$d/$m/out" 4 || return 1
    w=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$d/$m/out/p.png")
    echo "model $m: 64x48 -> $w"; [[ $w == 256,192 ]] || return 1
    n=$(( n + 1 ))
  done
  (( n > 0 )) || return 99
  ST_NOTE="$n model(s)"
}
_stw_startvid() {   # a shaky-colour phone video whose logo is on screen from the first frame, then hops: -> $ST_O/ls/m.mp4
  local f d="$ST_O/ls"
  [[ -s $d/m.mp4 ]] && return 0
  f=$(label_font) || return 1
  mkdir -p "$d"
  wm() { local e="enable='between(t,$3,$4-0.001)'"; printf "drawbox=x=$1:y=$2:w=22:h=22:color=white@0.7:t=4:$e,drawtext=fontfile=$f:text=TokTik:fontsize=22:fontcolor=white@0.7:x=$(( $1 + 28 )):y=$(( $2 + 1 )):$e,drawtext=fontfile=$f:text=user_w6w:fontsize=13:fontcolor=white@0.6:x=$1:y=$(( $2 + 28 )):$e"; }
  ffmpeg -nostdin -v error -y -f lavfi -i "mandelbrot=s=360x640:r=15:start_scale=2.5:end_scale=0.3:inner=period" -t 20 \
    -vf "format=yuv420p,noise=alls=4:allf=t,$(wm 16 40 0 4),$(wm 220 520 4 20)" -c:v libx264 -crf 18 -preset ultrafast "$d/m.mp4"
}
_stc_logo_start() {   # moving mode: a logo on screen from the first frame (bright background there) that later sits elsewhere
  have_filter removelogo && have_filter tmedian && have_filter alphamerge && have_filter movie && have_filter drawtext || return 99
  local o
  _stw_startvid || return 99
  o=$(_stv --delogo --logo-detect --logo-mode moving --logo-no-open "$ST_O/ls/m.mp4" 2>&1); echo "$o"
  grep -qE 'top-left .*only at 0\.00-(3\.[5-9]|4\.)' <<<"$o" && grep -qE 'bottom-right .*only at (3\.[5-9]|4\.)' <<<"$o"
}
_stc_logo_start_fixed() {   # the same video in FIXED mode: the logo that is not at its place in the first picture must be found elsewhere
  have_filter removelogo && have_filter tmedian && have_filter alphamerge && have_filter movie && have_filter drawtext || return 99
  local o
  _stw_startvid || return 99
  o=$(_stv --delogo --logo-detect --logo-no-open "$ST_O/ls/m.mp4" 2>&1); echo "$o"
  grep -qE 'top-left .*only at 0\.00-(3\.[5-9]|4\.)' <<<"$o"
}
_stc_diag()    { local o; o=$(_stv --diagnose "$ST_S/v.mp4" 2>&1); echo "$o"; [[ $o == *"Frame"* || $o == *"problem"* || $o == *"No sync"* || $o == *"Audio"* ]]; }
_stc_quickfix() { cp "$ST_S/v.mp4" "$ST_S/q.mp4"; local o; o=$(_stv --quickfix "$ST_S/q.mp4" 2>&1); echo "$o"; [[ $o == *"verified"* ]]; }
_stc_repair()  { cp "$ST_S/v.mp4" "$ST_S/r.mp4"; local o; o=$(_stv --repair "$ST_S/r.mp4" 2>&1); echo "$o"; [[ $o == *"verified"* || $o == *"nothing to do"* ]]; }
_stc_lab()     { local o; o=$(_stv --repair-lab "$ST_S/v.mp4" 2>&1); echo "$o"; [[ $o == *"Best:"* ]]; }
_stc_parallel() {
  cp "$ST_S/v.mp4" "$ST_S/p1.mp4"; cp "$ST_S/v.mp4" "$ST_S/p2.mp4"
  env HOME="$ST_H" XDG_CONFIG_HOME="$ST_C" bash "$SELF" -y -j 2 -p fast --format mkv -o "$ST_O/par" "$ST_S/p1.mp4" "$ST_S/p2.mp4" >"$ST_O/par.log" 2>&1 &
  local pid=$!
  sleep 1; kill -WINCH "$pid" 2>/dev/null; sleep 1; kill -WINCH "$pid" 2>/dev/null     # the screen rotates twice
  wait_pid "$pid"
  cat "$ST_O/par.log"
  [[ -s $ST_O/par/p1_compressed.mkv && -s $ST_O/par/p2_compressed.mkv ]]
}
_stc_same_names() {   # two files with the same name, in parallel, relative output folder: both results must survive
  mkdir -p "$ST_S/a" "$ST_S/b"; cp "$ST_S/v.mp4" "$ST_S/a/same.mp4"; cp "$ST_S/v.mp4" "$ST_S/b/same.mp4"
  local f
  for f in mkv mp4; do
    ( cd "$ST_O" && _stv -y -j 2 -p fast --format "$f" -o rel "$ST_S/a/same.mp4" "$ST_S/b/same.mp4" ) || return 1
    [[ -s $ST_O/rel/same_compressed.$f && -s $ST_O/rel/same_compressed_1.$f ]] || { echo "a result is missing ($f)"; return 1; }
  done
}
_stc_report() {   # the log center: a warning and a failed install must both appear in the report
  local d=$ST_O/rep
  mkdir -p "$d/logs" "$d/ai"; printf 'x\nvc_sr.cpp:1: error: demo-problem in %s\n' "$HOME" > "$d/ai/install.log"
  ( CONF_DIR=$d; LOG=$d/last_run.log; JOURNAL=$d/logs/journal.log
    warn "demo-warning" 2>/dev/null; vc_report
    grep -q 'demo-warning' "$REPORT_FILE" && grep -q 'error: demo-problem' "$REPORT_FILE" && ! grep -qF "$HOME" "$REPORT_FILE" )
}
_stc_installer() {
  (
    CONF_DIR=$ST_C/vidcompress; mkdir -p "$CONF_DIR"
    local STATE=$ST_O/inst; mkdir -p "$STATE"; : > "$STATE/apt-get"; : > "$STATE/ffmpeg"; : > "$STATE/ffprobe"; : > "$STATE/awk"; : > "$STATE/find"
    tool_have() { [[ -e $STATE/$1 ]]; }
    apt-get() { [[ $* == *update* ]] && return 0; local p=${@: -1}; [[ $p == untrunc ]] && { echo "E: Unable to locate package"; return 100; }
                case $p in openssl-tool) : > "$STATE/openssl";; xz-utils) : > "$STATE/xz";; tar) : > "$STATE/tar";; esac; return 0; }
    termux-setup-storage() { :; }
    setup_run w6w
  ) 2>&1 | tee "$ST_O/inst.log"
  grep -q "Setup finished" "$ST_O/inst.log"
}
_stw_need() { tool_have openssl && tool_have tar && tool_have xz || return 99; }
_stc_w6w_pack() {
  _stw_need || return 99
  _stv --w6w pack "$ST_O/t.w6w" "$ST_S/v.mp4" "$ST_S/v.srt" "$ST_S/img.png" "$ST_S/note.txt" "$ST_S/run.sh" "$ST_S/blob.bin" --comment selftest || return 1
  [[ -s $ST_O/t.w6w ]]
}
_stc_w6w_info() {
  _stw_need || return 99
  local o k; o=$(_stv --w6w info "$ST_O/t.w6w" 2>&1); echo "$o"
  for k in VIDEO IMAGE TEXT SCRIPT SUBTITLE FILE; do [[ $o == *"$k"* ]] || { echo "kind not detected: $k"; return 1; }; done
}
_stc_w6w_extract() {
  _stw_need || return 99
  _stv --w6w extract "$ST_O/t.w6w" -o "$ST_O/x" || return 1
  local f
  for f in v.mp4 v.srt img.png note.txt run.sh blob.bin; do cmp -s "$ST_S/$f" "$ST_O/x/$f" || { echo "DIFFERENT: $f"; return 1; }; done
}
_stc_w6w_tamper() {
  _stw_need || return 99
  cp "$ST_O/t.w6w" "$ST_O/bad.w6w"; printf '\377' | dd of="$ST_O/bad.w6w" bs=1 seek=2000 conv=notrunc 2>/dev/null
  if _stv --w6w verify "$ST_O/bad.w6w"; then echo "tampered file was ACCEPTED"; return 1; fi
  if _stv --w6w extract "$ST_O/bad.w6w" -o "$ST_O/xbad"; then echo "tampered file was EXTRACTED"; return 1; fi
  return 0
}
_stc_w6w_wrongkey() {
  _stw_need || return 99
  if _stv2 --w6w verify "$ST_O/t.w6w"; then echo "opened with a different key"; return 1; fi
  return 0
}
_stc_w6w_password() {
  _stw_need || return 99
  W6W_PASSWORD='pw-123 test' _stv --w6w pack "$ST_O/p.w6w" "$ST_S/note.txt" "$ST_S/run.sh" --password || return 1
  W6W_PASSWORD='pw-123 test' _stv2 --w6w verify "$ST_O/p.w6w" || return 1          # opens on a "different phone"
  if W6W_PASSWORD='wrong' _stv2 --w6w verify "$ST_O/p.w6w"; then echo "wrong password accepted"; return 1; fi
  return 0
}
_stc_w6w_convert() {
  _stw_need || return 99
  _stv --w6w convert "$ST_O/t.w6w" --to mkv -o "$ST_O/cv" || return 1
  [[ -s $ST_O/cv/v.mkv ]] && ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$ST_O/cv/v.mkv" | grep -q subtitle
}
selftest() {   # $1 quick (default) | full
  local mode=${1:-quick} wd ST_H ST_C ST_C2 ST_S ST_O ST_LOG t0=$SECONDS
  local ST_OK=0 ST_BAD=0 ST_SKIP=0
  local -a ST_FAILED=()
  [[ $mode == quick || $mode == full || $mode == ai ]] || { err "Use: vc --selftest [quick|full|ai]"; return 1; }
  tool_have ffmpeg || { err "ffmpeg is not installed - run: vc --setup"; return 1; }
  wd=$(mktemp -d) || return 1
  ST_H=$wd/home; ST_C=$wd/cfg; ST_C2=$wd/cfg2; ST_S=$wd/src; ST_O=$wd/out; ST_LOG=$wd/selftest.log
  mkdir -p "$ST_H" "$ST_C" "$ST_C2" "$ST_S" "$ST_O"
  printf '\n%s== vc self-test (%s) ==%s   vc %s\n' "$C_B" "$mode" "$C_0" "$VERSION"
  if [[ $mode == ai ]]; then      # builds what is missing (network + a few minutes), then really runs every model
    local m rc=0
    mkdir -p "$CONF_DIR"; : > "$LOG"
    for m in lite standard art; do
      if ai_install "$m"; then _st "AI model $m (real 4x run)" _stc_ai "$m"; else ST_BAD=$(( ST_BAD + 1 )); fi
    done
    printf '\n  %d passed, %d failed\n' "$ST_OK" "$ST_BAD"
    (( ST_BAD )) && { rc=1; cp -f -- "$ST_LOG" "$CONF_DIR/selftest.log" 2>/dev/null; info "  Details: $(pretty "$CONF_DIR/selftest.log")"; }
    rm -rf -- "$wd"; return $rc
  fi
  info "Tiny synthetic files in a temporary folder; your files and settings are not touched."
  _st "script syntax (bash -n)"             _stc_syntax
  _st "all required functions exist"        _stc_funcs
  _st "core tools (ffmpeg, ffprobe, awk)"   _stc_tools
  _st "make test media"                     _stc_media
  _st "compress -> MP4"                     _stc_compress mp4
  _st "compress -> MKV"                     _stc_compress mkv
  _st "compress -> WebM (VP9 + Opus)"       _stc_compress webm
  _st "extract frames = exact frame count"  _stc_frames
  _st "logo removal (find + paint out)"     _stc_logo
  _st "frame tracker programs load"         _stc_awk
  _st "diagnose"                            _stc_diag
  _st "quick fix (verified)"                _stc_quickfix
  _st "auto-repair (verified)"              _stc_repair
  _st ".w6w pack (self-checked)"            _stc_w6w_pack
  _st ".w6w contents detected by type"      _stc_w6w_info
  _st ".w6w extract = identical bytes"      _stc_w6w_extract
  _st ".w6w tampered file refused"          _stc_w6w_tamper
  _st ".w6w wrong key refused"              _stc_w6w_wrongkey
  _st ".w6w password mode (other phone)"    _stc_w6w_password
  _st ".w6w convert (video + subtitle)"     _stc_w6w_convert
  _st ".w6w old format still opens"         _stc_w6w_legacy
  _st ".w6w hostile file runs nothing"      _stc_w6w_hostile
  _st "subtitle encodings (no iconv needed)" _stc_sub_encodings
  _st "subtitles into MKV (nothing lost)"   _stc_subs_mkv
  if [[ $mode == full ]]; then
    _st "moving logo (3 hops, with timeline)" _stc_logo_moving
    _st "logo on screen from the first frame" _stc_logo_start
    _st "same, fixed mode (logo elsewhere at start)" _stc_logo_start_fixed
    _st "frame stabilizer (shaky TV -> still)" _stc_frame
    _st "frame stabilizer (other modes)"    _stc_frame_modes
    _st "AI engine, real run (if installed)" _stc_ai
    _st "enhancer (picture + video, 2x)" _stc_enhance
    _st "parallel batch + screen rotation"  _stc_parallel
    _st "same names in parallel, both kept"  _stc_same_names
    _st "repair lab"                        _stc_lab
    _st "log report (nothing private)"       _stc_report
    _st "installer logic (fake packages)"   _stc_installer
  fi
  printf '\n  %d passed, %d failed, %d skipped  (%ds)\n' "$ST_OK" "$ST_BAD" "$ST_SKIP" $(( SECONDS - t0 ))
  mkdir -p "$CONF_DIR" 2>/dev/null; cp -f -- "$ST_LOG" "$CONF_DIR/selftest.log" 2>/dev/null
  if (( ST_BAD )); then
    printf '  %sFailed:%s %s\n' "$C_R" "$C_0" "${ST_FAILED[*]}"
    info "  Details: $(pretty "$CONF_DIR/selftest.log")  - send me the failed lines and this file."
    rm -rf -- "$wd"; return 1
  fi
  ok "Everything tested passed on this phone."
  rm -rf -- "$wd"; return 0
}
main() {
  local STUDIO=0 FRAMES_MODE=0 RACE_MODE="" W6W_MODE=0 LAB_MODE=0
  refresh_cols; trap refresh_cols WINCH
  case ${1:-} in
    --setup)   case ${2:-} in core|w6w|perf|repair|extras|ai|all) do_setup "$2"; exit $?;; *) do_setup all; exit $?;; esac;;
    --doctor)  check_deps; exit 0;;
    --report)  mkdir -p "$CONF_DIR"; set_defaults; load_conf "$CONF"; vc_report; report_save; ui_copy "$REPORT_FILE"; exit 0;;
    --logs)    mkdir -p "$CONF_DIR"; set_defaults; load_conf "$CONF"
               if is_tty; then log_menu; else vc_report; cat -- "$REPORT_FILE"; fi; exit 0;;
    --selftest) selftest "${2:-quick}"; exit $?;;
    --install) do_install; exit;;
    --version) echo "VidCompress $VERSION  by $CREATOR  ($WEBSITE)"; exit;;
    --help|-h) usage; exit;;
    --sub)     STUDIO=1; shift;;
  esac

  mkdir -p "$CONF_DIR" "$PROF_DIR"
  if (( $(fsize "$JOURNAL") > 262144 )); then tail -c 131072 "$JOURNAL" > "$JOURNAL.t" && mv -f "$JOURNAL.t" "$JOURNAL"; fi
  journal RUN "vc $VERSION $*"
  set_defaults
  load_conf "$CONF"
  # sanitize values loaded from an older config
  case $SUB_MODE in off|soft|burn) ;; *) SUB_MODE=soft;; esac
  case $FINISH_ACTION in summary|open) ;; *) FINISH_ACTION=menu;; esac
  case $OUT_EXT in mp4|mkv|webm|mov|avi|ts) ;; *) OUT_EXT=mp4;; esac
  [[ $DEINT =~ ^[01]$ ]] || DEINT=1
  [[ $AUTOCROP =~ ^[01]$ ]] || AUTOCROP=0
  [[ $KEEP_SUBS =~ ^[01]$ ]] || KEEP_SUBS=1
  [[ $PARALLEL_JOBS =~ ^[1-8]$ ]] || PARALLEL_JOBS=1
  [[ $SUB_SIZE =~ ^[0-9]+$ ]] || SUB_SIZE=24
  [[ -n $SUB_LANG ]] || SUB_LANG=fa
  [[ $SKIP_DONE =~ ^[01]$ ]] || SKIP_DONE=0
  case $FRAME_FMT in jpg|png|bmp|webp) ;; *) FRAME_FMT=jpg;; esac
  [[ $FRAME_Q =~ ^[0-9]+$ ]] && (( FRAME_Q >= 1 && FRAME_Q <= 31 )) || FRAME_Q=2
  [[ $FRAME_STEP =~ ^[0-9]+$ ]] || FRAME_STEP=1
  [[ $FRAME_H =~ ^[0-9]+$ ]] || FRAME_H=0
  [[ $SCALER == lanczos ]] || SCALER=bicubic
  case $AI_MODEL in lite|standard|art) ;; *) AI_MODEL=lite;; esac
  [[ $CORES == auto || $CORES == all || $CORES =~ ^[0-9]+([-,][0-9]+)*$ ]] || CORES=auto
  [[ $THREADS =~ ^[0-9]+$ ]] && (( THREADS <= 128 )) || THREADS=0

  # --- long options (override config)
  local newargs=() a
  while (( $# )); do
    case $1 in
      --srt|--srt-burn)
        [[ $1 == --srt-burn ]] && SUB_MODE=burn || SUB_MODE=soft
        if (( $# >= 2 )); then SUB_FILE=$2; shift 2; else shift; fi;;
      --nosrt)    SUB_MODE=off; shift;;
      --keepsubs) KEEP_SUBS=1; shift;;
      --nosubs)   KEEP_SUBS=0; shift;;
      --mkv)      OUT_EXT=mkv; LOGO_KEEPEXT=0; shift;;
      --delogo)        LOGO_MODE=1; shift;;
      --logo-detect)   LOGO_MODE=1; LOGO_DETECT_ONLY=1; shift;;
      --logo-box)      if (( $# >= 2 )); then LOGO_BOXES+=("$2"); LOGO_MODE=1; shift 2; else err "--logo-box needs X:Y:W:H"; exit 1; fi;;
      --logo-sens)     if (( $# >= 2 )); then LOGO_SENS=${2,,}; shift 2; else err "--logo-sens needs low | normal | high"; exit 1; fi;;
      --logo-fill)     if (( $# >= 2 )); then LOGO_FILL=${2,,}; shift 2; else err "--logo-fill needs smart | simple | box"; exit 1; fi;;
      --logo-preview)  LOGO_PREVIEW=1; shift;;
      --logo-mode)     if (( $# >= 2 )); then LOGO_TYPE=${2,,}; LOGO_MODE=1; shift 2; else err "--logo-mode needs fixed | moving"; exit 1; fi;;
      --logo-window)   if (( $# >= 2 )); then LOGO_WINDOW=$2; shift 2; else err "--logo-window needs seconds (default 5)"; exit 1; fi;;
      --logo-windows)  if (( $# >= 2 )); then LOGO_MAXWIN=$2; shift 2; else err "--logo-windows needs a number (default 36)"; exit 1; fi;;
      --logo-overlap)  if (( $# >= 2 )); then LOGO_OVERLAP=$2; shift 2; else err "--logo-overlap needs a percent (0-80, default 50)"; exit 1; fi;;
      --logo-no-refine) LOGO_AUTOREFINE=0; shift;;
      --logo-fast-seek) LOGO_FASTSEEK=1; shift;;
      --logo-no-open)  LOGO_AUTOOPEN=0; shift;;
      --frame-stab)    if (( $# >= 2 )); then FS_MODE=${2,,}; shift 2; else err "--frame-stab needs a mode: inplace | crop | lock | isolate | global"; exit 1; fi;;
      --frame-bg)      if (( $# >= 2 )); then FS_BG=${2,,}; shift 2; else err "--frame-bg needs black | alpha"; exit 1; fi;;
      --frame-smooth)  if (( $# >= 2 )); then FS_SMOOTH=$2; shift 2; else err "--frame-smooth needs seconds (0 = hold completely still)"; exit 1; fi;;
      --frame-inset)   if (( $# >= 2 )); then FS_INSET=$2; shift 2; else err "--frame-inset needs a percent (cuts that much of the frame's edge away)"; exit 1; fi;;
      --frame-margin)  if (( $# >= 2 )); then FS_MARGIN=$2; shift 2; else err "--frame-margin needs a percent (inplace: how far around the frame the steadied picture reaches)"; exit 1; fi;;
      --frame-aspect)  if (( $# >= 2 )); then FS_ASPECT=$2; shift 2; else err "--frame-aspect needs W:H (for example 16:9)"; exit 1; fi;;
      --frame-corners) if (( $# >= 2 )); then FS_CORNERS=$2; shift 2; else err "--frame-corners needs \"x,y x,y x,y x,y\""; exit 1; fi;;
      --frame-pick)    if (( $# >= 2 )); then FS_PICK=$2; shift 2; else err "--frame-pick needs the number of a candidate"; exit 1; fi;;
      --frame-detail)  if (( $# >= 2 )); then FS_DETAIL=${2,,}; shift 2; else err "--frame-detail needs low | normal | high"; exit 1; fi;;
      --frame-detect)  FS_DETECT_ONLY=1; [[ -z $FS_MODE ]] && FS_MODE=crop; shift;;
      --frame-preview) FS_PREVIEW=1; shift;;
      --enhance)       ENH_MODE=1; shift;;
      --enhance-analyze) ENH_MODE=1; ENH_ANALYZE_ONLY=1; shift;;
      --enhance-preset) if (( $# >= 2 )); then ENH_MODE=1; ENH_PRESET=${2,,}; shift 2; else err "--enhance-preset needs auto | clean | restore | crisp | upscale"; exit 1; fi;;
      --enhance-level)  if (( $# >= 2 )); then ENH_MODE=1; ENH_LEVEL=$2; shift 2; else err "--enhance-level needs 1 (gentle), 2 (normal) or 3 (strong)"; exit 1; fi;;
      --enhance-scale)  if (( $# >= 2 )); then ENH_MODE=1; ENH_SCALE=${2,,}; shift 2; else err "--enhance-scale needs auto | none | 2x | 3x | 4x | 1080p | 2160p | 1920x1080"; exit 1; fi;;
      --enhance-denoise) if (( $# >= 2 )); then ENH_MODE=1; ENH_DENOISE=${2,,}; shift 2; else err "--enhance-denoise needs auto | off | 1 | 2 | 3"; exit 1; fi;;
      --enhance-deblock) if (( $# >= 2 )); then ENH_MODE=1; ENH_DEBLOCK=${2,,}; shift 2; else err "--enhance-deblock needs auto | off | 1 | 2 | 3"; exit 1; fi;;
      --enhance-sharpen) if (( $# >= 2 )); then ENH_MODE=1; ENH_SHARPEN=${2,,}; shift 2; else err "--enhance-sharpen needs auto | off | 0.1 - 0.85"; exit 1; fi;;
      --enhance-color)  if (( $# >= 2 )); then ENH_MODE=1; ENH_COLOR=${2,,}; shift 2; else err "--enhance-color needs auto | on | off"; exit 1; fi;;
      --enhance-grain)  if (( $# >= 2 )); then ENH_MODE=1; ENH_GRAIN=${2,,}; shift 2; else err "--enhance-grain needs auto | on | off"; exit 1; fi;;
      --enhance-fps)    if (( $# >= 2 )); then ENH_MODE=1; ENH_FPS=$2; shift 2; else err "--enhance-fps needs a number (frame-rate interpolation, slow)"; exit 1; fi;;
      --enhance-format) if (( $# >= 2 )); then ENH_MODE=1; ENH_IMGFMT=${2,,}; shift 2; else err "--enhance-format needs same | png | jpg | webp"; exit 1; fi;;
      --enhance-engine) if (( $# >= 2 )); then ENH_MODE=1; ENH_ENGINE=${2,,}; shift 2; else err "--enhance-engine needs auto | classic | ai"; exit 1; fi;;
      --enhance-ai-cmd) if (( $# >= 2 )); then ENH_MODE=1; ENH_AI_CMD=$2; shift 2; else err "--enhance-ai-cmd needs a command with {indir} {outdir} {scale}"; exit 1; fi;;
      --enhance-ai-model) if (( $# >= 2 )); then ENH_AI_MODEL=$2; shift 2; else err "--enhance-ai-model needs a model name"; exit 1; fi;;
      --enhance-ai-limit) if (( $# >= 2 )); then ENH_AI_MAXMIN=$2; shift 2; else err "--enhance-ai-limit needs minutes"; exit 1; fi;;
      --ai-install)    AI_INSTALL_ONLY=1; shift;;
      --ai-status)     AI_STATUS_ONLY=1; shift;;
      --ai-model)      if (( $# >= 2 )); then AI_MODEL=${2,,}; shift 2; else err "--ai-model needs lite | standard | art"; exit 1; fi;;
      --ai-tile)       if (( $# >= 2 )); then AI_TILE=$2; shift 2; else err "--ai-tile needs a number (picture tile size, default 128)"; exit 1; fi;;
      --ai-threads)    if (( $# >= 2 )); then AI_THREADS=$2; shift 2; else err "--ai-threads needs a number (default: the fast cores)"; exit 1; fi;;
      --enhance-ai-max) if (( $# >= 2 )); then ENH_AI_MAXFRAMES=$2; shift 2; else err "--enhance-ai-max needs a number of pictures"; exit 1; fi;;
      --format)   if (( $# >= 2 )); then OUT_EXT=${2,,}; LOGO_KEEPEXT=0; shift 2; else err "--format needs mp4 | mkv | webm | mov | avi | ts"; exit 1; fi;;
      --no-deint) DEINT=0; shift;;
      --autocrop) AUTOCROP=1; shift;;
      --repair)   REPAIR_ACTION=repair; shift;;
      --diagnose) REPAIR_ACTION=diagnose; shift;;
      --quickfix) REPAIR_ACTION=quickfix; shift;;
      --sync-shift)
        if [[ $2 =~ ^-?[0-9]+$ ]]; then REPAIR_SHIFT_MS=$2; REPAIR_ACTION=shift; shift 2
        else err "--sync-shift needs a number of milliseconds (e.g. --sync-shift 250)"; exit 1; fi;;
      --fps)        if (( $# >= 2 )); then REPAIR_FPS=$2; shift 2; else err "--fps needs a value"; exit 1; fi;;
      --repair-crf) if [[ $2 =~ ^[0-9]+$ ]]; then REPAIR_CRF=$2; shift 2; else err "--repair-crf needs a number"; exit 1; fi;;
      --repair-preset)
        if (( $# >= 2 )); then REPAIR_PRESET=$2; shift 2; else err "--repair-preset needs a value"; exit 1; fi;;
      --oldtv)    REPAIR_OLDTV=1; shift;;
      --stereo)   REPAIR_STEREO=1; shift;;
      --frames)   FRAMES_MODE=1; shift;;
      --race)        RACE_MODE=presets; shift;;
      --race-cores)  RACE_MODE=cores; shift;;
      --stamina|--heat) RACE_MODE=stamina; shift;;
      --race-all)    RACE_MODE=all; shift;;
      --no-quality)  NOQUALITY=1; shift;;
      --cpu)         CPU_MODE=1; shift;;
      --repair-lab)  LAB_MODE=1; shift;;
      --ref)         if (( $# >= 2 )); then REPAIR_REF=$2; shift 2; else err "--ref needs a healthy video file"; exit 1; fi;;
      --sample)      LAB_SAMPLE=1; shift;;
      --w6w)         W6W_MODE=1; shift;;
      --squeeze)     W6W_SQUEEZE=1; shift;;
      --password)    W6W_PWMODE=1; shift;;
      --to)          if (( $# >= 2 )); then W6W_TO=${2,,}; shift 2; else err "--to needs a format (mp4, png, mp3 ...)"; exit 1; fi;;
      --comment)     if (( $# >= 2 )); then W6W_COMMENT=$2; shift 2; else err "--comment needs a text"; exit 1; fi;;
      --tune)        TUNE_MODE=1; shift;;
      --goal)        if (( $# >= 2 )); then TUNE_GOAL=${2,,}; shift 2; else err "--goal needs speed | balanced | size | quality"; exit 1; fi;;
      --cores)    if (( $# >= 2 )); then CORES=${2,,}; shift 2; else err "--cores needs auto | all | a list like 4-7"; exit 1; fi;;
      --threads)  if (( $# >= 2 )); then THREADS=$2; shift 2; else err "--threads needs a number (0 = auto)"; exit 1; fi;;
      --resume)   SKIP_DONE=1; shift;;
      --lanczos)  SCALER=lanczos; shift;;
      --bicubic)  SCALER=bicubic; shift;;
      --frame-format)  if (( $# >= 2 )); then FRAME_FMT=${2,,}; shift 2; else err "--frame-format needs jpg|png|bmp|webp"; exit 1; fi;;
      --frame-quality) if (( $# >= 2 )); then FRAME_Q=$2; shift 2; else err "--frame-quality needs 1-31"; exit 1; fi;;
      --frame-height)  if (( $# >= 2 )); then FRAME_H=$2; shift 2; else err "--frame-height needs a number"; exit 1; fi;;
      --frame-step)    if (( $# >= 2 )); then
                         case ${2,,} in key|keys|keyframes|i) FRAME_STEP=0;; *) FRAME_STEP=$2;; esac
                         shift 2
                       else err "--frame-step needs N or 'key'"; exit 1; fi;;
      *) newargs+=("$1"); shift;;
    esac
  done
  set -- "${newargs[@]}"
  if [[ -n $REPAIR_FPS ]] && ! awk -v x="$(frac2dec "$REPAIR_FPS")" 'BEGIN{ exit !(x + 0 > 0) }'; then
    err "Bad --fps value: $REPAIR_FPS"; exit 1
  fi
  if [[ ! $REPAIR_CRF =~ ^[0-9]+$ ]] || (( REPAIR_CRF < 0 || REPAIR_CRF > 51 )); then
    err "Bad --repair-crf value (0-51)."; exit 1
  fi
  case $REPAIR_PRESET in
    ultrafast|superfast|veryfast|faster|fast|medium|slow|slower|veryslow) ;;
    *) err "Bad --repair-preset value."; exit 1;;
  esac
  case $OUT_EXT in mp4|mkv|webm|mov|avi|ts) ;; *) err "--format must be mp4, mkv, webm, mov, avi or ts."; exit 1;; esac
  case $LOGO_SENS in low|normal|high) ;; *) err "--logo-sens must be low, normal or high."; exit 1;; esac
  case $LOGO_FILL in smart|simple|box) ;; *) err "--logo-fill must be smart, simple or box."; exit 1;; esac
  case $LOGO_TYPE in fixed|moving) ;; *) err "--logo-mode must be fixed or moving."; exit 1;; esac
  [[ $LOGO_WINDOW =~ ^[0-9]+(\.[0-9]+)?$ ]] && awk -v w="$LOGO_WINDOW" 'BEGIN{ exit !(w >= 1.5 && w <= 60) }' || { err "--logo-window must be 1.5 - 60 seconds."; exit 1; }
  [[ $LOGO_MAXWIN =~ ^[0-9]+$ ]] && (( LOGO_MAXWIN >= 2 && LOGO_MAXWIN <= 300 )) || { err "--logo-windows must be 2 - 300."; exit 1; }
  [[ $LOGO_OVERLAP =~ ^[0-9]+$ ]] && (( LOGO_OVERLAP <= 80 )) || { err "--logo-overlap must be 0 - 80 (percent)."; exit 1; }
  if (( ENH_MODE )); then
    case $ENH_PRESET in auto|clean|restore|crisp|upscale|ai) ;; *) err "--enhance-preset: use auto | clean | restore | crisp | upscale | ai."; exit 1;; esac
    ai_model_info "$AI_MODEL" || { err "--ai-model: use lite | standard | art."; exit 1; }
    [[ $AI_TILE =~ ^[0-9]+$ && $AI_THREADS =~ ^[0-9]+$ && $ENH_AI_MAXMIN =~ ^[0-9]+$ ]] || { err "--ai-tile, --ai-threads and --enhance-ai-limit must be numbers."; exit 1; }
    [[ $ENH_LEVEL =~ ^[123]$ ]] || { err "--enhance-level must be 1, 2 or 3."; exit 1; }
    case $ENH_ENGINE in auto|classic|ai) ;; *) err "--enhance-engine: use auto | classic | ai."; exit 1;; esac
    [[ $ENH_DENOISE =~ ^(auto|off|on|[123])$ ]] || { err "--enhance-denoise: auto | off | on | 1 | 2 | 3."; exit 1; }
    [[ $ENH_DEBLOCK =~ ^(auto|off|on|[123])$ ]] || { err "--enhance-deblock: auto | off | on | 1 | 2 | 3."; exit 1; }
    [[ $ENH_SHARPEN =~ ^(auto|off|on|0?\.[0-9]+|[01])$ ]] || { err "--enhance-sharpen: auto | off | a number such as 0.4."; exit 1; }
    [[ $ENH_COLOR =~ ^(auto|on|off)$ ]] || { err "--enhance-color: auto | on | off."; exit 1; }
    [[ $ENH_GRAIN =~ ^(auto|on|off)$ ]] || { err "--enhance-grain: auto | on | off."; exit 1; }
    [[ $ENH_FPS =~ ^([0-9]+(\.[0-9]+)?)?$ ]] || { err "--enhance-fps must be a number."; exit 1; }
    [[ $ENH_IMGFMT =~ ^(|same|png|jpg|jpeg|webp)$ ]] || { err "--enhance-format: same | png | jpg | webp."; exit 1; }
    [[ $ENH_AI_MAXFRAMES =~ ^[0-9]+$ ]] || { err "--enhance-ai-max must be a number."; exit 1; }
    (( LOGO_MODE )) || [[ -n $FS_MODE ]] && { err "The enhancer works on its own: run it after (or before) --delogo / --frame-stab, not together."; exit 1; }
  fi
  if [[ -n $FS_MODE ]]; then
    case $FS_MODE in inplace|crop|lock|isolate|global) ;; *) err "--frame-stab: use inplace | crop | lock | isolate | global."; exit 1;; esac
    case $FS_BG in black|alpha) ;; *) err "--frame-bg: use black or alpha."; exit 1;; esac
    case $FS_DETAIL in low|normal|high) ;; *) err "--frame-detail: use low | normal | high."; exit 1;; esac
    [[ $FS_SMOOTH =~ ^([0-9]+(\.[0-9]+)?)?$ ]] || { err "--frame-smooth must be a number of seconds."; exit 1; }
    [[ $FS_INSET =~ ^[0-9]+(\.[0-9]+)?$ ]] && awk -v v="$FS_INSET" 'BEGIN{ exit !(v < 40) }' || { err "--frame-inset must be 0 - 40 (percent)."; exit 1; }
    [[ $FS_MARGIN =~ ^([0-9]+(\.[0-9]+)?)?$ ]] || { err "--frame-margin must be a percent."; exit 1; }
    [[ $FS_ASPECT =~ ^([0-9.]+:[0-9.]+)?$ ]] || { err "--frame-aspect must look like 16:9."; exit 1; }
    [[ $FS_PICK =~ ^[0-9]+$ ]] || { err "--frame-pick must be a number."; exit 1; }
    (( LOGO_MODE )) && { err "The logo remover and the frame stabilizer work one after the other: run --delogo first, then --frame-stab on its result."; exit 1; }
  fi
  case $TUNE_GOAL in ""|speed|balanced|size|quality) ;; *) err "--goal must be speed, balanced, size or quality."; exit 1;; esac
  [[ $CORES == auto || $CORES == all || $CORES =~ ^[0-9]+([-,][0-9]+)*$ ]] || { err "--cores must be auto, all or a list like 4-7."; exit 1; }
  [[ $THREADS =~ ^[0-9]+$ ]] && (( THREADS <= 128 )) || { err "--threads must be 0-128."; exit 1; }
  case $FRAME_FMT in jpg|jpeg|png|bmp|webp) [[ $FRAME_FMT == jpeg ]] && FRAME_FMT=jpg;; *) err "Bad --frame-format (jpg | png | bmp | webp)."; exit 1;; esac
  [[ $FRAME_Q =~ ^[0-9]+$ ]] && (( FRAME_Q >= 1 && FRAME_Q <= 31 )) || { err "--frame-quality must be 1-31."; exit 1; }
  [[ $FRAME_STEP =~ ^[0-9]+$ ]] || { err "--frame-step must be a number or 'key'."; exit 1; }
  [[ $FRAME_H =~ ^[0-9]+$ ]] || { err "--frame-height must be a number."; exit 1; }

  local OPT PRESET_ARG="" OV_T="" OV_C="" OV_R="" OV_F="" OV_S="" OV_K="" OV_A="" OV_O="" OV_J="" OV_TS="" OV_TE="" OV_D=0 AUTO=0
  # short options may come before OR after the files:  vc movie.mp4 -p turbo -y
  local rest=() ch ov i
  while (( $# )); do
    a=$1; shift
    case $a in
      --) rest+=("$@"); break;;
      -[!-]*)
        i=1
        while (( i < ${#a} )); do
          ch=${a:i:1}
          case $ch in
            p|t|c|r|f|s|k|a|S|E|o|j)
              if (( i + 1 < ${#a} )); then ov=${a:i+1}
              elif (( $# )); then ov=$1; shift
              else err "Option -$ch needs a value."; exit 1; fi
              case $ch in
                p) PRESET_ARG=$ov;; t) OV_T=$ov;; c) OV_C=$ov;; r) OV_R=$ov;;
                f) OV_F=$ov;; s) OV_S=$ov;; k) OV_K=$ov;; a) OV_A=$ov;;
                S) OV_TS=$ov;; E) OV_TE=$ov;; o) OV_O=$ov;; j) OV_J=$ov;;
              esac
              break;;
            d) OV_D=1;;
            y) AUTO=1;;
            h) usage; exit 0;;
            *) err "Unknown option: -$ch"; usage; exit 1;;
          esac
          i=$(( i + 1 ))
        done;;
      *) rest+=("$a");;
    esac
  done
  set -- "${rest[@]}"

  if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
    err "ffmpeg/ffprobe not found."
    if is_tty && yesno "Install now?" y; then do_setup; else echo "Run: vc --setup   (or: pkg install ffmpeg)"; exit 1; fi
    command -v ffmpeg >/dev/null 2>&1 || exit 1
  fi

  detect_ff_caps
  NCPU=$(nproc --all 2>/dev/null || nproc 2>/dev/null || echo 4)
  apply_cores; calc_threads 1
  if (( CPU_MODE )); then device_report; exit 0; fi
  (( LOGO_MODE )) && logo_defaults        # quality-keeping base; explicit options below still win
  [[ -n $FS_MODE ]] && fs_defaults
  (( ENH_MODE )) && enh_defaults
  if [[ -n $PRESET_ARG ]]; then apply_preset "$PRESET_ARG" || { err "Unknown preset: $PRESET_ARG"; exit 1; }; fi
  [[ -n $OV_K ]] && { case $OV_K in x265|x264|av1|vp9|hw265|hw264) CODEC=$OV_K;; *) err "Unknown codec: $OV_K"; exit 1;; esac; PRESET_NAME=custom; }
  [[ -n $OV_C ]] && { CRF=$OV_C; TARGET_MB=0; PRESET_NAME=custom; }
  [[ -n $OV_T ]] && { TARGET_MB=$OV_T; PRESET_NAME=custom; }
  [[ -n $OV_R ]] && { HEIGHT=$OV_R; PRESET_NAME=custom; }
  [[ -n $OV_F ]] && { FPS=$OV_F; PRESET_NAME=custom; }
  [[ -n $OV_S ]] && { SPEED=$OV_S; PRESET_NAME=custom; }
  [[ -n $OV_J ]] && { PARALLEL_JOBS=$OV_J; }
  if [[ -n $OV_A ]]; then
    case $OV_A in copy|none) AUDIO=$OV_A;; *[!0-9]*) err "Bad -a value"; exit 1;; *) AUDIO=aac; ABR=$OV_A;; esac
    PRESET_NAME=custom
  fi
  [[ -n $OV_O ]] && OUTDIR=${OV_O/#\~/$HOME}
  if (( W6W_MODE )); then w6w_cli "$@"; exit $?; fi
  if [[ -n $OV_TS ]]; then TRIM_START=$(to_sec "$OV_TS") || { err "Bad -S time"; exit 1; }; fi
  if [[ -n $OV_TE ]]; then
    if [[ $OV_TE == +* ]]; then      # +N = N seconds after the start
      ov=$(to_sec "${OV_TE#+}") || { err "Bad -E time"; exit 1; }
      TRIM_END=$(awk -v a="${TRIM_START:-0}" -v b="$ov" 'BEGIN{ printf "%.3f", a + b }')
    else TRIM_END=$(to_sec "$OV_TE") || { err "Bad -E time"; exit 1; }; fi
  fi
  (( OV_D )) && DELETE_ORIG=1
  for OPT in CRF TARGET_MB HEIGHT FPS ABR PARALLEL_JOBS; do
    [[ ${!OPT} =~ ^[0-9]+$ ]] || { err "Invalid numeric value for $OPT: ${!OPT}"; exit 1; }
  done
  (( PARALLEL_JOBS >= 1 && PARALLEL_JOBS <= 8 )) || { err "-j must be 1-8"; exit 1; }

  local f skipped_out=0
  for a in "$@"; do
    if [[ -d $a ]]; then
      while IFS= read -r f; do
        if (( FRAMES_MODE )) || [[ -n $RACE_MODE ]] || ! is_vc_output "$f"; then add_sel "$f"; else skipped_out=$(( skipped_out + 1 )); fi
      done < <(list_videos "$a")
    elif [[ -f $a ]]; then add_sel "$a"
    else err "Not found: $a"; fi
  done
  (( skipped_out )) && info "Skipped $skipped_out file(s) that look like earlier vc outputs (add them by name to include them)."

  trap on_int INT TERM
  trap cleanup EXIT

  if (( LOGO_MODE )); then
    (( ${#SELECTED[@]} )) || { err "Usage: vc --delogo FILE ... [--logo-box X:Y:W:H] [--logo-sens low|normal|high] [--logo-fill smart|simple|box] [--logo-preview] [--logo-detect]"; exit 1; }
    mkdir -p "$CONF_DIR"; : > "$LOG"
    if (( LOGO_DETECT_ONLY )); then LOGO_CONFIRM=0; logo_detect_report "${SELECTED[@]}"; exit 0; fi
    if (( AUTO )); then NONINTERACTIVE=1; LOGO_CONFIRM=0
    else PARALLEL_JOBS=1; is_tty && LOGO_CONFIRM=1; fi
    run_batch
    exit $?
  fi
  if (( AI_STATUS_ONLY )); then mkdir -p "$CONF_DIR"; ai_status; exit 0; fi
  if (( AI_INSTALL_ONLY )); then
    mkdir -p "$CONF_DIR"; : > "$LOG"
    ai_model_info "$AI_MODEL" || { err "--ai-model: use lite | standard | art."; exit 1; }
    ai_install "$AI_MODEL"; rc=$?; (( rc == 0 )) && ai_status; exit $rc
  fi
  if (( ENH_MODE )); then
    (( ${#SELECTED[@]} )) || { err "Usage: vc --enhance FILE ... [--enhance-preset auto|restore|upscale|crisp|clean] [--enhance-scale 2x] [--enhance-analyze]"; exit 1; }
    mkdir -p "$CONF_DIR"; : > "$LOG"
    (( AUTO )) && NONINTERACTIVE=1
    enh_run "${SELECTED[@]}"
    exit $?
  fi
  if [[ -n $FS_MODE ]]; then
    (( ${#SELECTED[@]} )) || { err "Usage: vc --frame-stab inplace|crop|lock|isolate|global FILE ... [--frame-bg black|alpha] [--frame-corners \"x,y x,y x,y x,y\"] [--frame-detect]"; exit 1; }
    mkdir -p "$CONF_DIR"; : > "$LOG"
    if (( FS_DETECT_ONLY )); then FS_CONFIRM=0; fs_detect_report "${SELECTED[@]}"; exit 0; fi
    if (( AUTO )); then NONINTERACTIVE=1; FS_CONFIRM=0
    else PARALLEL_JOBS=1; is_tty && FS_CONFIRM=1; fi
    run_batch
    exit $?
  fi
  if (( TUNE_MODE )); then
    if (( ${#SELECTED[@]} )); then auto_tune "${SELECTED[0]}"; exit $?
    elif [[ -t 0 ]]; then auto_tune ""; exit $?
    else err "Usage: vc --tune FILE [--goal speed|balanced|size|quality]"; exit 1; fi
  fi
  if [[ -n $RACE_MODE ]]; then
    local race_f=""
    if (( ${#SELECTED[@]} )); then race_f=${SELECTED[0]}
    elif [[ ! -t 0 ]]; then err "Usage: vc --race | --race-cores | --stamina | --race-all FILE"; exit 1; fi
    case $RACE_MODE in
      presets) preset_race "$race_f";;
      cores)   cores_race "$race_f";;
      stamina) stamina_test "$race_f";;
      all)     race_all "$race_f";;
    esac
    exit $?
  fi
  if (( FRAMES_MODE )); then
    if (( ${#SELECTED[@]} == 0 )); then
      [[ -t 0 ]] || { err "Usage: vc --frames FILE -S START -E END"; exit 1; }
      frames_flow; exit $?
    fi
    (( ${#SELECTED[@]} == 1 )) || { err "--frames works on exactly one video."; exit 1; }
    if [[ -z $TRIM_START && -z $TRIM_END ]] && [[ -t 0 ]]; then frames_flow "${SELECTED[0]}"; exit $?; fi
    NONINTERACTIVE=1
    extract_frames "${SELECTED[0]}" "$TRIM_START" "$TRIM_END" 0 "$OUTDIR"
    exit $?
  fi
  if (( LAB_MODE )); then
    (( ${#SELECTED[@]} == 1 )) || { err "Usage: vc --repair-lab FILE [--ref HEALTHY_FILE] [--sample]"; exit 1; }
    repair_lab "${SELECTED[0]}" "$REPAIR_REF"
    exit $?
  fi
  if [[ -n $REPAIR_ACTION ]]; then
    local rf
    case $REPAIR_ACTION in
      diagnose)
        (( ${#SELECTED[@]} )) || { err "Usage: vc --diagnose FILE"; exit 1; }
        diag_queue
        exit 0;;
      quickfix)
        (( ${#SELECTED[@]} )) || { err "Usage: vc --quickfix FILE"; exit 1; }
        REPAIR_AUTO=1
        queue_run "Quick fix" quickfix_file
        exit $?;;
      shift)
        (( ${#SELECTED[@]} )) || { err "Usage: vc --sync-shift MS FILE [FILE ...]"; exit 1; }
        REPAIR_AUTO=1
        if (( ${#SELECTED[@]} == 1 )); then sync_shift_file "${SELECTED[0]}" "$REPAIR_SHIFT_MS"; exit $?; fi
        QUEUE_MS=$REPAIR_SHIFT_MS
        queue_run "Audio shift" q_shift
        exit $?;;
      repair)
        if (( ${#SELECTED[@]} )); then
          repair_batch
          exit $?
        elif [[ -t 0 ]]; then
          repair_menu
          exit 0
        else
          err "Usage: vc --repair FILE ...  (no files given and no terminal for the menu)"
          exit 1
        fi;;
    esac
  fi

  if (( STUDIO )); then
    [[ -t 0 ]] || { err "--sub needs an interactive terminal."; exit 1; }
    sub_studio
    exit 0
  fi

  if (( AUTO )); then
    NONINTERACTIVE=1
    (( ${#SELECTED[@]} )) || { err "No input files given."; exit 1; }
    print_plan
    run_batch
    local rc=$?
    finish_flow
    exit $rc
  fi
  first_run_offer
  main_menu
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
