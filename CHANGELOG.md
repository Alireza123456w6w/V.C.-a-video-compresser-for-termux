# VidCompress — Changelog

All notable user-facing changes documented here are based on the version history embedded in [`vc.sh`](vc.sh). The entries below summarize the script's own documented release history; they do not imply that every version has a separate Git tag.

## [3.9.2]

### Added
- Added an animated progress display with a progress bar, stage, elapsed time and estimated remaining time across operations.
- Added a Log Center (`vc --logs`, `vc --report`) to collect diagnostic information, copy or save reports, share logs and review warnings/errors.
- Added an AI prerequisite group available through `vc --setup ai`.

### Improved
- Setup installs only missing prerequisites and no longer requests `libomp` for the AI engine.
- Warnings and errors are recorded in a journal for inclusion in diagnostic reports.

## [3.9.1]

### Fixed
- Added Android `liblog` and `libandroid` link dependencies for the AI tool, with linker errors shown when compilation fails.
- Reuse a completed ncnn build when an AI tool install was interrupted, instead of rebuilding ncnn.

### Improved
- Install AI build tools one package at a time and preserve the previous AI install log.
- Shortened the AI center's engine and model status display.

## [3.9.0]

### Added
- Redesigned the main menu with grouped options, an adaptive two-column layout and `NO_COLOR` support.
- Added an AI center to the interactive menu.

### Fixed
- Prevented parallel jobs processing same-named inputs from overwriting or losing outputs.
- Fixed relative output directories for MKV, WebM and two-pass encodes.
- Fixed repeated timestamps when exporting frames, including AI frame export.
- Temporary directories used by AI, logo-removal and frame-stabilizer workflows are now cleaned up on Ctrl+C.

### Improved
- AI builds choose a job count based on available memory and retry with one job if needed.
- Stalled AI downloads are stopped, and the selected AI model is remembered.

## [3.8.3]

### Fixed
- Self-test timeout handling now stops the complete test process group, including child FFmpeg processes, instead of stopping only the test wrapper.
- Improved fixed-logo detection for logos that are not in their original position in the first frame.
- The AI build status now prints the complete 40-character ncnn source commit.

## [3.8.2]

### Fixed
- Improved moving-logo and fixed-logo detection when a logo appears in the first frame or changes position.
- Moving mode now checks detected logo outlines across stretches where the logo is absent.
- Fixed mode now checks for logos that are not in their original first-frame position.
- Removed the duplicated `free_bytes` helper.

## [3.8.1]

### Security
- Hardened `.w6w` manifest handling and integrity verification to prevent hostile vault manifests from executing commands.
- Limited subtitle language tags to safe destination names.
- Updated file finder checks so odd or malformed paths are ignored.

### Improved
- New `.w6w` vault files use a 16-byte salt and PBKDF2-HMAC-SHA256; older files remain readable.
- Fixed Frame Stabilizer tracking by resolving an AWK variable-name conflict.
- AI enhancement now verifies the ncnn source commit and model file hashes.
- AI video enhancement preserves variable-frame-rate video length and checks free space before processing.
- Expanded quick and full self-tests to build ncnn and test all three AI models.

## [3.8.0]

### Added
- Added AI image and video enhancement with Real-ESRGAN through ncnn on the phone CPU.
- Added automatic download, build and management for ncnn source, model files and the small enhancement tool.
- Added `--ai-install`, `--ai-status`, `--ai-model`, `--ai-tile` and `--ai-threads`.

### Fixed
- Fixed frame detection on phone videos with variable frame-rate timestamp issues.

## [3.7.0]

### Added
- Added an image and video enhancer with automatic analysis of noise, blocking, softness, brightness and color.
- Added `auto`, `restore`, `upscale`, `crisp` and `clean` enhancement presets.
- Added enhancement levels and controls for each processing stage.
- Added `--enhance-analyze` for a non-writing analysis and processing preview.
- Added support for Real-ESRGAN, RealSR and Waifu2x ncnn when available.

## [3.6.0]

### Added — Frame Stabilizer
- Added frame detection and tracking for four-sided objects such as screens, phone displays, paper sheets and picture frames.
- Added five modes: `crop`, `lock`, `isolate`, `inplace` and `global`.
- Added numbered detection preview and candidate selection with `--frame-pick`.
- Added manual corner coordinates with `--frame-corners`, supporting pixel or percentage coordinates.
- Added controls including `--frame-bg`, `--frame-detect`, `--frame-smooth`, `--frame-inset`, `--frame-aspect`, `--frame-detail` and `--frame-preview`.
- Added transparent WebM/VP9 output for supported `lock` and `isolate` workflows.
- Tracking uses sub-pixel edge tracking and does not require a GPU or Python.
- The documented default encode uses x264 CRF 16 and copies audio; explicit compression options can override output defaults.

## [3.5.3]

### Improved
- Improved moving-logo detection at the beginning and end of videos.
- Added overlapping, shorter scan windows and support for up to 90 windows to improve detection of short-lived logos.
- Refined logo transition timing with a 12 fps presence scan.
- Expanded fixed-logo sampling to cover the full video range.
- Re-checks detected logos at near-full resolution to tighten detection regions.
- Added `--logo-overlap`, `--logo-no-refine` and `--logo-fast-seek`.
- Changed moving-logo defaults to a 3-second window and up to 90 windows.

## [3.5.2]

### Fixed
- Built-in conversion for Windows-1250 through Windows-1258 and code page 874 no longer depends on `iconv`.
- Improved handling of Persian, Arabic, Russian, Turkish, Greek, Hebrew, Baltic, Central European, Thai and Vietnamese single-byte subtitle encodings.
- `iconv` remains needed for Chinese, Japanese and Korean encodings.
- Expanded self-tests for legacy subtitle encodings and improved MKV subtitle-test diagnostics.

## [3.5.1]

### Fixed
- Rebuilt MKV subtitle embedding to retain existing PGS/VobSub bitmap tracks.
- Preserved existing ASS/SSA styling and positioning.
- Preserved attached MKV fonts.
- Prevented unnecessary audio re-encoding in MKV embedding workflows.
- Improved handling of Windows-1256, UTF-16 and other non-UTF-8 subtitle text.
- Fixed subtitle matching for filenames containing square brackets, asterisks and question marks.
- Improved handling of MKV files without a reported duration.
- Added free-space checks and result verification before replacing a target file.

### Added
- Option to make the newly embedded subtitle track the default track.
- Summary of retained audio, subtitle and attachment streams.

## [3.5]

### Added
- Phone-wide subtitle finder for Subtitle Studio and compression settings.
- Matching-name priority, text search, numbered selection and manual path entry.

### Fixed
- Fixed subtitle selection when several matching SRT files are found.
- Improved non-interactive fallback behavior when no terminal is available.

## [3.4]

### Added
- Moving-logo detection for watermarks that change position or appear and disappear over time.
- Numbered logo preview and editor to resize, move, retime, remove, add or re-scan detected regions.

### Fixed
- Improved FFmpeg filter availability detection across FFmpeg 8.x output layouts.

## [3.3]

### Added
- Automatic fixed-logo and watermark detection and removal.
- Preview and confirmation workflow.
- Manual logo boxes and shape-following fill workflow.

### Fixed
- Fixed full self-tests waiting for hidden terminal input during diagnostics and Repair Lab tests.
- Removed duplicate and unused helper functions and reduced repeated encoder-list checks.

## [3.2]

### Fixed
- Restored missing `.w6w` helper functions and added checks for incomplete script files.
- Vault creation now re-opens and verifies its output before reporting success.
- Improved extraction safety by selecting requested items, rejecting links and unusual archive entries, and sanitizing names.
- Improved preservation of original videos by decoding the complete compressed output before deleting the source.

### Improved
- Password-mode vaults use PBKDF2-HMAC-SHA256 with 600,000 rounds; older 200,000-round files remain supported.

### Added
- Expanded self-test coverage for compression, containers, frames, repair, parallel jobs, phone rotation, installer and the `.w6w` vault.

## [3.1.1]

### Fixed
- Improved parallel batch waiting during terminal resize and phone rotation.
- Improved progress reporting for single-file and parallel runs.

## [3.1]

### Added
- Repair Lab benchmarks available repair paths, verifies results and keeps the best fully repaired output.
- Automatic dependency setup through `vc --setup`.
- Dependency diagnostics through `vc --doctor`.

### Fixed
- Accepted VP9 through the command line.

## [3.0]

### Added
- Expanded input-format support for formats FFmpeg can decode.
- Added MP4, MKV, WebM, MOV, AVI and TS output containers.
- Added VP9 and the `web` preset for WebM output.
- Added automatic deinterlacing and optional black-bar cropping.
- Added the encrypted `.w6w` vault for supported media and document files.

## [2.8]

### Added
- Queue selection for Repair & Sync and batch tools, allowing users to choose one, several or all queued videos.

## [2.7]

### Improved
- Expanded the phone-wide video finder and folder browser.
- Added add-all behavior and improved folder navigation.
- Improved queue selection display.

## [2.6]

### Added
- Shared queue processing for repair, diagnosis, audio shifting, GIF creation, audio extraction, thumbnails and video information.
- Repair rescue mode, output verification, disk-space checks and preservation of original file dates.

## [2.5]

### Added
- Phone-wide video finder with newest-first listing and text search.
- Auto-Tune benchmarks presets, scores quality with SSIM, tests CPU settings and saves recommended device settings.
- Added Speed Lab to the main menu.

## [2.4]

### Added
- Optional big-core pinning for devices with mixed performance cores.
- CPU-layout tests, quality-aware preset racing, thermal-throttling tests and configurable encoder thread budgets.

## [2.3]

### Added
- Frame extractor for every frame in a selected time range, including variable-frame-rate sources.
- Preset race for measuring encode speed, output size and estimated time on the current device.
- Lanczos downscaling option and resume mode.

### Improved
- Reduced FFprobe overhead and improved parallel CPU sharing.
- Copy AAC audio when it already meets the selected target bitrate.

## [2.2]

### Fixed
- Improved Android MP4 output handling by building temporary MP4 files on fast local storage before moving completed files.
- Improved repair speed and timestamp handling.

### Improved
- Repair diagnosis samples the start, middle and end of a video and uses repair tiers to avoid unnecessary full re-encodes.

## [2.1]

### Added
- Repair & Sync Center for diagnosis, automatic repair, quick remux and audio shifting.
- CLI repair controls including `--repair`, `--diagnose`, `--quickfix`, `--sync-shift`, `--oldtv` and `--stereo`.

## [2.0]

### Added
- Subtitle Studio for soft embedding, hard burning, extraction and removal.
- Results view with comparison table and side-by-side comparison video.
- Parallel batch compression and AV1 (SVT-AV1) support.
- GIF creation, audio extraction, thumbnail/contact sheets and folder browsing.
- MP4/MKV output and configurable subtitle handling.

---

## Versioning notes

- Current script version documented in `vc.sh`: **3.9.2**.
- This changelog follows the version history embedded in the script.
- Optional encoders and FFmpeg filters depend on the FFmpeg build installed on the device. Run `vc --doctor` to inspect available components.
- For installation and usage instructions, see [`README.md`](README.md).
