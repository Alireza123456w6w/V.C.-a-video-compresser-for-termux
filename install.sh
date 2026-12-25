#!/usr/bin/env bash
# =============================================================================
#  VidCompress Manager 2.0  |  Creator: W6W  |  offers-pishnahadat.vercel.app
#
#  Install, update, repair, roll back and uninstall VidCompress (vc) - from a
#  touch-friendly menu or from the command line.
#
#  One-line install (no menu, installs / updates vc):
#     curl -fsSL https://raw.githubusercontent.com/Alireza123456w6w/V.C.-a-video-compresser-for-termux/main/install.sh | bash
#  Open the menu straight from the web:
#     curl -fsSL <same url> | bash -s -- --menu
#  After the first install the manager lives on your phone as:   vcman   (menu)   vcdel   (uninstall)
#
#  Commands:
#     (none)               menu in a terminal, quick install when piped
#     --menu               menu
#     --install            install or reinstall vc (+ vcman, vcdel)
#     --update             update only if a newer version exists
#     --check              only check for an update   (exit 0 = up to date, 10 = update available, 2 = offline)
#     --status             health check of the whole installation
#     --repair             re-download and reinstall everything, fix permissions
#     --rollback [N]       go back to a previous vc version (N-th newest backup)
#     --deps [GROUP]       install the extra tools via  vc --setup   (all|core|w6w|perf|repair|extras|ai)
#     --ai                 build the AI engine (vc --ai-install)
#     --from [FILE]        install a vc.sh that is already on the phone (no file: the newest one in Download)
#     --report             make a problem report, save it to Download and copy it
#     --logs               log menu
#     --selftest [full]    run  vc --selftest
#     --uninstall          remove vc.  Add:  --commands-only (default) | --purge | --purge-key
#  Options:  -y/--yes  --force (allow going back to an older version)  --test (self-test after installing)
#            --dry-run  --branch NAME  --sha256 HASH  -h/--help  -v/--version
#  Environment:  VC_BRANCH  VC_REPO  VC_RAW_BASE  VC_MIRROR  VC_SHA256  VC_BIN_DIR
#
#  New in 2.0: animated progress with percent; never downgrades silently; rollback to the oldest backup fixed;
#  install from a local file; jsDelivr mirror when GitHub is unreachable; restores the old vc when the new one
#  does not start; keeps vcman itself up to date; AI engine menu; problem report with one-key copy.
# =============================================================================

MGR_VERSION="2.0"
CREATOR="W6W"
WEBSITE="offers-pishnahadat.vercel.app"
REPO_DEFAULT="Alireza123456w6w/V.C.-a-video-compresser-for-termux"

REPO=${VC_REPO:-$REPO_DEFAULT}
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/vidcompress"
MGR_CONF="$CONF_DIR/manager.conf"
BACKUP_DIR="$CONF_DIR/backups"
LOG_FILE="$CONF_DIR/manager.log"
KEEP_BACKUPS=5
JOURNAL="$CONF_DIR/logs/journal.log"      # shared with vc: its log center shows manager errors too
OPT_PKGS=(gpac untrunc openssl-tool xz-utils less util-linux termux-api file git cmake make clang ffmpeg)   # packages "vc --setup" may have added

# ------------------------------------------------------------------ source ---
SAVED_BRANCH=""
[[ -r $MGR_CONF ]] && SAVED_BRANCH=$(sed -n 's/^BRANCH=\([A-Za-z0-9._\/-]*\)$/\1/p' "$MGR_CONF" 2>/dev/null | head -1)
BRANCH=${VC_BRANCH:-${SAVED_BRANCH:-main}}
set_raw_base() {
  RAW_BASE=${VC_RAW_BASE:-https://raw.githubusercontent.com/$REPO/$BRANCH}
  if [[ -n ${VC_MIRROR+x} ]]; then MIRROR_BASE=$VC_MIRROR
  elif [[ -n ${VC_RAW_BASE:-} ]]; then MIRROR_BASE=""
  else MIRROR_BASE=https://cdn.jsdelivr.net/gh/$REPO@$BRANCH; fi
}
set_raw_base

# ------------------------------------------------------------------- paths ---
if [[ -n ${VC_BIN_DIR:-} ]]; then BIN_DIR=$VC_BIN_DIR
elif [[ -n ${PREFIX:-} && -d ${PREFIX}/bin && -w ${PREFIX}/bin ]]; then BIN_DIR=$PREFIX/bin
elif [[ $(id -u 2>/dev/null) == 0 ]]; then BIN_DIR=/usr/local/bin
else BIN_DIR=$HOME/.local/bin; fi

# ------------------------------------------------------------------ colors ---
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  C_B=$'\e[1m'; C_D=$'\e[2m'; C_R=$'\e[31m'; C_G=$'\e[32m'; C_Y=$'\e[33m'; C_C=$'\e[36m'; C_0=$'\e[0m'
else
  C_B=; C_D=; C_R=; C_G=; C_Y=; C_C=; C_0=
fi
journal() {   # warnings and errors, kept for the report (never re-creates a folder that was just uninstalled)
  [[ -d $CONF_DIR ]] || return 0
  [[ -d ${JOURNAL%/*} ]] || mkdir -p "${JOURNAL%/*}" 2>/dev/null || return 0
  local t='~'
  printf '%(%F %T)T %-4s mgr: %s\n' -1 "$1" "${2//"$HOME"/$t}" >> "$JOURNAL" 2>/dev/null; return 0
}
ok()   { printf '%s\n' "${C_G}✔ $*${C_0}"; }
warn() { journal WARN "$*"; printf '%s\n' "${C_Y}! $*${C_0}" >&2; }
err()  { journal ERR "$*"; printf '%s\n' "${C_R}✘ $*${C_0}" >&2; }
info() { printf '%s\n' "${C_C}$*${C_0}"; }
dim()  { printf '%s\n' "${C_D}$*${C_0}"; }
step() { printf '\n %sStep %s/%s%s  %s\n' "$C_B" "$1" "$2" "$C_0" "$3"; logf "step $1/$2: $3"; }

# ------------------------------------------------- progress (same look as vc) ---
TERM_COLS=""; UI_TICK=0; UI_TASK_PID=""; UI_FILE=""; UI_TOTAL=0; SIMPLE=0
refresh_cols() { local c; c=$(tput cols 2>/dev/null) || c=${COLUMNS:-44}; [[ $c =~ ^[0-9]+$ ]] || c=44; TERM_COLS=$c; }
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
wait_pid() {   # $1 pid -> its exit status; a trapped signal (screen rotation = SIGWINCH) must NOT end the wait early
  local p=$1 rc=0
  while :; do
    wait "$p" 2>/dev/null; rc=$?
    if (( rc > 128 )) && kill -0 "$p" 2>/dev/null; then continue; fi
    break
  done
  return $rc
}
_pct_size()  { local z; z=$(stat -c %s -- "$UI_FILE" 2>/dev/null) || return 0; (( UI_TOTAL > 0 )) && echo $(( z * 100 / UI_TOTAL )); }

ui_width() { [[ -n $TERM_COLS ]] || refresh_cols; UI_W=$TERM_COLS; (( UI_W > 56 )) && UI_W=56; (( UI_W < 24 )) && UI_W=24; }
ui_rule()  { local l; ui_width; printf -v l '%*s' $(( UI_W - 2 )) ''; printf ' %s%s%s\n' "$C_D" "${l// /─}" "$C_0"; }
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

row()  { printf '  %-15s %s\n' "$1" "$2"; }

banner() {
  ui_rule
  printf '  %sVidCompress Manager %s%s  ·  by %s\n' "$C_B$C_C" "$MGR_VERSION" "$C_0" "$CREATOR"
  printf '  %s%s%s\n' "$C_D" "$WEBSITE" "$C_0"
  ui_rule
}

# --------------------------------------------------------------- terminal ----
TTY=""; INTERACTIVE=0
if [[ -t 0 ]]; then TTY=/dev/stdin
elif ( : </dev/tty ) 2>/dev/null; then TTY=/dev/tty; fi
[[ -n $TTY ]] && INTERACTIVE=1

ASSUME_YES=0; DRY=0
ask() {   # $1 prompt  $2 default  -> REPLY
  local a=""
  if (( INTERACTIVE )); then printf '%s' "$1" >&2; IFS= read -r a < "$TTY" || a=""; fi
  REPLY=${a:-${2:-}}
}
confirm() {   # $1 prompt  $2 default y|n   (--yes answers yes)
  local def=${2:-n} hint="y/N"
  [[ $def == y ]] && hint="Y/n"
  (( ASSUME_YES )) && return 0
  (( INTERACTIVE )) || { [[ $def == y ]]; return; }
  ask "$1 [$hint] " "$def"
  [[ ${REPLY,,} == y* ]]
}
pause() { (( INTERACTIVE )) && { printf '\n' >&2; ask "${C_D}Press Enter to continue...${C_0}" ""; }; }
clear_screen() { [[ -t 1 ]] && printf '\033[2J\033[H'; }

# ------------------------------------------------------------- work folder ---
WORK=$(mktemp -d 2>/dev/null) || { err "Cannot create a temporary folder."; exit 1; }
cleanup() {
  [[ -n $UI_TASK_PID ]] && kill -TERM -- "-$UI_TASK_PID" 2>/dev/null
  [[ -n ${WORK:-} && -d $WORK ]] && rm -rf -- "$WORK"
}
trap cleanup EXIT
trap 'echo; warn "Interrupted."; exit 130' INT TERM

# ----------------------------------------------------------------- helpers ---
is_termux() { [[ ${PREFIX:-} == *com.termux* || -n ${TERMUX_VERSION:-} ]]; }
human() { awk -v b="${1:-0}" 'BEGIN { split("B KB MB GB", u, " "); i = 1; while (b >= 1024 && i < 4) { b /= 1024; i++ } if (i == 1) printf "%d %s", b, u[i]; else printf "%.1f %s", b, u[i] }'; }
free_bytes() { df -Pk -- "$1" 2>/dev/null | awk 'NR==2 && $4 ~ /^[0-9]+$/ { printf "%.0f", $4 * 1024; f = 1 } END { if (!f) printf "0" }'; }
path_bytes() { du -sk -- "$1" 2>/dev/null | awk '{ printf "%.0f", $1 * 1024 }'; }
sha_of() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
logf() { [[ -d $CONF_DIR ]] && printf '%s  %s\n' "$(date '+%F %T')" "$*" >> "$LOG_FILE" 2>/dev/null; return 0; }
ver_of_file() { sed -n 's/^VERSION="\([^"]*\)".*/\1/p' "$1" 2>/dev/null | head -1; }
local_ver() { [[ -f $BIN_DIR/vc ]] && ver_of_file "$BIN_DIR/vc"; }
ver_gt() { [[ $1 != "$2" && $(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1) == "$1" ]]; }   # $1 newer than $2
in_path() { case ":$PATH:" in *":$BIN_DIR:"*) return 0;; esac; return 1; }
is_mgr_file() { [[ -f $1 ]] && grep -q '^MGR_VERSION=' "$1" 2>/dev/null; }
is_vc_file()  { [[ -f $1 ]] && grep -q '^VERSION="' "$1" 2>/dev/null && grep -q 'VidCompress' "$1" 2>/dev/null && ! is_mgr_file "$1"; }
mgr_ver_of()  { sed -n 's/^MGR_VERSION="\([^"]*\)".*/\1/p' "$1" 2>/dev/null | head -1; }
vc_at_least() { local v; v=$(local_ver); [[ -n $v ]] && ! ver_gt "$1" "$v"; }
run_vc() {   # vc needs the real keyboard, also when this script came through a pipe
  if [[ $TTY == /dev/tty ]]; then "$BIN_DIR/vc" "$@" </dev/tty; else "$BIN_DIR/vc" "$@"; fi
}

# ------------------------------------------------------ package manager ------
PM=none; SUDO=""
detect_pm() {
  if is_termux && command -v pkg >/dev/null 2>&1; then PM=pkg
  elif command -v apt-get >/dev/null 2>&1; then PM=apt
  elif command -v dnf >/dev/null 2>&1; then PM=dnf
  elif command -v pacman >/dev/null 2>&1; then PM=pacman
  elif command -v apk >/dev/null 2>&1; then PM=apk
  fi
  if [[ $PM != pkg && $PM != none && $(id -u 2>/dev/null) != 0 ]] && command -v sudo >/dev/null 2>&1; then SUDO=sudo; fi
}
pm_install() {   # one package; never reads our standard input
  case $PM in
    pkg|apt) if command -v apt-get >/dev/null 2>&1; then
               DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef "$1"
             else pkg install -y "$1"; fi;;
    dnf)    $SUDO dnf install -y "$1";;
    pacman) $SUDO pacman -S --noconfirm "$1";;
    apk)    $SUDO apk add "$1";;
    *)      return 1;;
  esac </dev/null
}
pm_refresh() {
  case $PM in
    pkg) pkg update -y;;
    apt) $SUDO apt-get update;;
    *)   return 0;;
  esac </dev/null
}
have_pkg() { is_termux && dpkg -s "$1" >/dev/null 2>&1; }
ensure_core() {   # curl + ffmpeg, only what is missing, one by one with a live line
  local need=() p missing=()
  command -v curl >/dev/null 2>&1   || need+=(curl)
  command -v ffmpeg >/dev/null 2>&1 || need+=(ffmpeg)
  (( ${#need[@]} == 0 )) && { dim "  curl and ffmpeg are present."; return 0; }
  detect_pm
  if [[ $PM == none ]]; then warn "Please install by hand: ${need[*]}"; return 1; fi
  if (( DRY )); then info "[dry-run] would install: ${need[*]}"; return 0; fi
  for p in "${need[@]}"; do
    if ! ui_task "install $p" "$WORK/pm.log" - pm_install "$p"; then
      ui_task "refresh package lists" "$WORK/pm.log" - pm_refresh
      ui_task "install $p (again)" "$WORK/pm.log" - pm_install "$p"
    fi
    command -v "$p" >/dev/null 2>&1 || missing+=("$p")
  done
  [[ -d $CONF_DIR && -s $WORK/pm.log ]] && cat "$WORK/pm.log" >> "$LOG_FILE" 2>/dev/null
  if (( ${#missing[@]} )); then
    warn "Could not install: ${missing[*]}  (check your internet, then run again)"
    tail -n 4 "$WORK/pm.log" 2>/dev/null | sed 's/^/    /' >&2
    return 1
  fi
  return 0
}

# --------------------------------------------------------------- download ----
curl_get()    { curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 600 --speed-limit 512 --speed-time 60 -o "$2" "$1"; }
remote_size() { curl -sIL --connect-timeout 6 --max-time 10 "$1" 2>/dev/null | tr -d '\r' | awk 'tolower($1) == "content-length:" { n = $2 } END { print n + 0 }'; }
FROM_MIRROR=0
fetch() {   # $1 file name in the repository  $2 destination -> curl's exit code. FROM_MIRROR=1 when the CDN copy was used
  local rc
  FROM_MIRROR=0; : > "$WORK/curl.err"
  UI_FILE=$2; UI_TOTAL=$(remote_size "$RAW_BASE/$1")
  ui_task "download $1" "$WORK/curl.err" _pct_size curl_get "$RAW_BASE/$1" "$2"; rc=$?
  (( rc == 0 || rc == 22 )) && return $rc          # 22 = GitHub answered: no such file
  [[ -n $MIRROR_BASE ]] || return $rc
  warn "GitHub is not reachable - trying the jsDelivr mirror (it can be a few hours behind)."
  UI_TOTAL=$(remote_size "$MIRROR_BASE/$1")
  ui_task "mirror: $1" "$WORK/curl.err" _pct_size curl_get "$MIRROR_BASE/$1" "$2"; rc=$?
  (( rc == 0 )) && FROM_MIRROR=1
  return $rc
}
REMOTE_VER=""; LATEST_VER=""; LATEST_STATE=""
validate_script() {   # $1 file  $2 label  $3 marker text that must appear in it
  local f=$1
  [[ -s $f ]] || { err "The $2 file is empty."; return 1; }
  [[ $(head -c 2 "$f" 2>/dev/null) == '#!' ]] || { err "The $2 file is not a script (wrong URL or branch \"$BRANCH\"?)."; return 1; }
  grep -q "$3" "$f" || { err "The file does not look like $2."; return 1; }
  ! grep -q $'\r$' "$f" || { err "$2 has Windows line endings (CRLF) - it would not run."; return 1; }
  tail -n 6 "$f" | grep -qE 'main "\$@"|^esac' || { err "The $2 file is incomplete (cut off) - NOT installing it."; return 1; }
  bash -n "$f" 2>/dev/null || { err "The $2 file has a syntax error - NOT installing it."; return 1; }
  return 0
}
fetch_vc() {   # -> $WORK/vc.new validated, REMOTE_VER set
  local frc
  fetch vc.sh "$WORK/vc.new"; frc=$?
  if (( frc != 0 )); then
    err "Download failed: $RAW_BASE/vc.sh"
    [[ -s $WORK/curl.err ]] && dim "  $(tail -n 1 "$WORK/curl.err")"
    if (( frc == 22 )); then err "GitHub answered \"not found\": is the file really named vc.sh, and is the branch \"$BRANCH\" right? (Advanced -> change branch)"
    else err "Check your internet connection."; fi
    return 2
  fi
  validate_script "$WORK/vc.new" "vc.sh" "VidCompress" || return 1
  REMOTE_VER=$(ver_of_file "$WORK/vc.new")
  [[ -n $REMOTE_VER ]] || { err "Cannot read the version number from vc.sh."; return 1; }
  if [[ -n ${VC_SHA256:-} ]]; then
    command -v sha256sum >/dev/null 2>&1 || { err "sha256sum is missing, cannot verify the download."; return 1; }
    [[ $(sha_of "$WORK/vc.new") == "${VC_SHA256,,}" ]] || { err "SHA-256 does not match - the download was NOT installed."; return 1; }
    ok "SHA-256 verified."
  fi
  return 0
}
remote_version_quick() {   # newest vc version from the first 128 KB.   return 0 ok | 1 no connection | 3 file not found on GitHub
  local data rc code base
  for base in "$RAW_BASE" "$MIRROR_BASE"; do
    [[ -n $base ]] || continue
    data=$(curl -sSL --connect-timeout 6 --max-time 10 -r 0-131071 -w '\n__HTTP__%{http_code}' "$base/vc.sh" 2>/dev/null); rc=$?
    (( rc == 0 )) || continue
    code=${data##*__HTTP__}; data=${data%$'\n'__HTTP__*}
    case $code in 404|403|410) return 3;; esac
    [[ $code == 2* || $code == 0 || $code == 000 ]] || continue
    printf '%s\n' "$data" | sed -n 's/^VERSION="\([^"]*\)".*/\1/p' | head -1
    return 0
  done
  return 1
}
refresh_latest() {   # sets LATEST_VER and LATEST_STATE: current | update | new | offline | notfound
  local rc lv
  LATEST_VER=$(remote_version_quick); rc=$?
  LATEST_STATE=""
  if (( rc == 1 )); then LATEST_STATE="offline"; return 1; fi
  if (( rc == 3 )) || [[ -z $LATEST_VER ]]; then LATEST_STATE="notfound"; return 1; fi
  lv=$(local_ver)
  if [[ -z $lv ]]; then LATEST_STATE="new"
  elif ver_gt "$LATEST_VER" "$lv"; then LATEST_STATE="update"
  else LATEST_STATE="current"; fi
  return 0
}
fetch_changelog() {
  [[ -n $RAW_BASE ]] || return 1
  curl_get "$RAW_BASE/CHANGELOG.md" "$WORK/CHANGELOG.md" 2>/dev/null \
    || { [[ -n $MIRROR_BASE ]] && curl_get "$MIRROR_BASE/CHANGELOG.md" "$WORK/CHANGELOG.md" 2>/dev/null; } || return 1
  [[ -s $WORK/CHANGELOG.md ]] || return 1
  grep -q '^# .*Changelog' "$WORK/CHANGELOG.md" 2>/dev/null || return 1
  return 0
}
show_changelog() {   # $1 old version (empty = latest only)  $2 new version
  local oldv=${1:-} newv=${2:-} line v active=0 found=0
  [[ -n $newv ]] || newv=$LATEST_VER
  if [[ -n $oldv ]]; then echo "${C_B}What's new ($oldv -> $newv)${C_0}"
  else echo "${C_B}What's new in $newv${C_0}"
  fi
  while IFS= read -r line; do
    if [[ $line =~ ^##\ \[([^]]+)\] ]]; then
      v=${BASH_REMATCH[1]}
      active=0
      if [[ -n $oldv ]]; then
        if ver_gt "$v" "$oldv" && ! ver_gt "$v" "$newv"; then active=1; found=1; fi
      elif [[ $v == "$newv" ]]; then
        active=1; found=1
      fi
      (( active )) && printf '%s\n' "$line"
    elif [[ $line == "## "* ]]; then
      active=0
    elif (( active )); then
      printf '%s\n' "$line"
    fi
  done < "$WORK/CHANGELOG.md"
  (( found )) || dim "  No changelog entries were found for this version."
}
changelog_from_script() {   # $1 vc script  $2 old version ("" = only $3)  $3 new version : the notes in the script's own header
  local line v active=0 n=0
  while IFS= read -r line; do
    [[ $line == VERSION=* ]] && break
    if [[ $line =~ ^#[[:space:]]+What\'s\ new\ in\ ([0-9]+(\.[0-9]+)*) ]]; then
      v=${BASH_REMATCH[1]}; active=0
      if [[ -n $2 ]]; then ver_gt "$v" "$2" && ! ver_gt "$v" "$3" && active=1
      else [[ $v == "$3" ]] && active=1; fi
    elif [[ $line != "#"* || $line == "#" || $line == "# ===="* ]]; then active=0; continue; fi
    if (( active )); then
      printf '%s\n' "${line#\#}"
      (( ++n >= 30 )) && { dim "  ... (more in the changelog)"; break; }
    fi
  done < "$1"
}
show_update_changelog() {   # $1 old version  $2 new version  [$3 the installed script: its notes always match it]
  local notes=""
  [[ -n ${3:-} && -f $3 ]] && notes=$(changelog_from_script "$3" "$1" "$2")
  echo
  if [[ -n $notes ]]; then echo "${C_B}What's new${1:+ ($1 -> $2)}${C_0}"; printf '%s\n' "$notes"
  elif fetch_changelog; then show_changelog "$1" "$2"
  else dim "  Changelog is unavailable for this release."; fi
}

# ---------------------------------------------------------- file placement ---
put_file() {   # $1 source  $2 destination   (atomic: build next to it, then rename)
  local tmp="$2.new.$$"
  if (( DRY )); then info "[dry-run] would write $2"; return 0; fi
  mkdir -p "$(dirname -- "$2")" 2>/dev/null
  if install -m 755 "$1" "$tmp" 2>/dev/null || { cp -f "$1" "$tmp" 2>/dev/null && chmod 755 "$tmp"; }; then
    mv -f "$tmp" "$2" 2>/dev/null && return 0
  fi
  rm -f "$tmp" 2>/dev/null
  return 1
}
BACKUPS=()
list_backups() { BACKUPS=(); local f; while IFS= read -r f; do [[ -n $f ]] && BACKUPS+=("$f"); done < <(ls -1t "$BACKUP_DIR"/vc-*.sh 2>/dev/null); }
backup_vc() {
  [[ -f $BIN_DIR/vc ]] || return 0
  (( DRY )) && { info "[dry-run] would back up the current vc"; return 0; }
  mkdir -p "$BACKUP_DIR" 2>/dev/null || return 1
  local v dest i; v=$(local_ver); v=${v:-unknown}
  dest="$BACKUP_DIR/vc-$v-$(date +%Y%m%d-%H%M%S).sh"
  cp -f "$BIN_DIR/vc" "$dest" 2>/dev/null || return 1
  chmod 755 "$dest" 2>/dev/null
  list_backups
  for (( i = KEEP_BACKUPS; i < ${#BACKUPS[@]}; i++ )); do rm -f -- "${BACKUPS[i]}"; done
  BACKUP_LAST=$dest
  return 0
}
install_helpers() {   # vcman (this manager, the newest of: installed / running / on GitHub) + vcdel
  local best="" bv="" f v tmp="$WORK/vcman.new"
  for f in "$BIN_DIR/vcman" "${BASH_SOURCE[0]:-}"; do
    [[ -f $f ]] && is_mgr_file "$f" || continue
    v=$(mgr_ver_of "$f")
    [[ -z $bv ]] || ver_gt "$v" "$bv" || [[ $v == "$bv" && $f == "${BASH_SOURCE[0]:-}" ]] || continue
    best=$f; bv=$v
  done
  if curl_get "$RAW_BASE/install.sh" "$tmp" 2>/dev/null && validate_script "$tmp" "install.sh" '^MGR_VERSION=' 2>/dev/null; then
    v=$(mgr_ver_of "$tmp")
    if [[ -z $bv ]] || ver_gt "$v" "$bv"; then best=$tmp; bv=$v; fi
  fi
  [[ -n $best ]] || { warn "Could not get the manager script - vcman / vcdel were not installed (vc itself is fine)."; return 1; }
  if [[ $best != "$BIN_DIR/vcman" ]]; then put_file "$best" "$BIN_DIR/vcman" || { warn "Cannot write $BIN_DIR/vcman"; return 1; }; fi
  dim "  manager $bv"
  if (( ! DRY )); then
    cat > "$WORK/vcdel.new" <<'VCDEL'
#!/usr/bin/env bash
# vcdel - uninstall VidCompress (opens the uninstall menu of vcman)
exec "$(dirname -- "$(readlink -f -- "$0")")/vcman" --uninstall "$@"
VCDEL
    put_file "$WORK/vcdel.new" "$BIN_DIR/vcdel" || { warn "Cannot write $BIN_DIR/vcdel"; return 1; }
  fi
  return 0
}

# ----------------------------------------------------------------- install ---
check_system() {
  mkdir -p "$BIN_DIR" 2>/dev/null
  [[ -d $BIN_DIR && -w $BIN_DIR ]] || { err "Cannot write to $BIN_DIR (run as root or set VC_BIN_DIR)."; return 1; }
  command -v curl >/dev/null 2>&1 || { err "curl is missing: pkg install curl"; return 1; }
  local fr; fr=$(free_bytes "$BIN_DIR")
  if (( fr > 0 && fr < 20971520 )); then err "Not enough free space in $BIN_DIR ($(human "$fr") free, 20 MB needed)."; return 1; fi
  return 0
}
verify_install() {   # $1 the file that was installed: identical, and it really starts and reports its version
  local out
  cmp -s "$1" "$BIN_DIR/vc" || return 1
  out=$("$BIN_DIR/vc" --version </dev/null 2>&1) || return 1
  [[ $out == *"$REMOTE_VER"* ]]
}
guard_downgrade() {   # $1 installed version  $2 new version -> 0 = go on
  [[ -n $1 ]] && ver_gt "$1" "$2" || return 0
  warn "The new file is OLDER ($2) than the installed vc ($1)."
  (( FORCE )) && return 0
  if (( INTERACTIVE && ! ASSUME_YES )); then
    ask "Go back to $2 anyway? [y/N] " n
    [[ ${REPLY,,} == y* ]] && return 0
  fi
  info "  Kept vc $1.   (To go back on purpose add --force)"
  return 1
}
restore_last() {
  [[ -n ${BACKUP_LAST:-} && -f $BACKUP_LAST ]] || return 1
  put_file "$BACKUP_LAST" "$BIN_DIR/vc" && warn "The previous version was restored."
}
post_test() {   # quick self-test of the new vc; go back when it fails
  info "  Running vc's quick self-test ..."
  run_vc --selftest && return 0
  err "The self-test failed."
  if (( INTERACTIVE && ! ASSUME_YES )); then confirm "Go back to the previous version?" n || return 1; fi
  restore_last
  return 1
}
fail_report() {   # an install failed: leave a report the person can send
  (( DRY )) && return 0
  mgr_report; report_save && info "Send that file (or run: vcman --report) to get help."
}
do_install() {   # $1 = install | update | repair | file
  local mode=${1:-install} oldv status=0 src="$WORK/vc.new"
  BACKUP_LAST=""
  mkdir -p "$CONF_DIR" 2>/dev/null
  step 1 5 "Checking your system"
  ensure_core || warn "Continuing - vc needs ffmpeg to work (vc --setup can install it)."
  check_system || return 1
  if [[ $mode == file ]]; then
    step 2 5 "Using the file on your phone"
  else
    step 2 5 "Downloading vc.sh  ($BRANCH)"
    fetch_vc; status=$?
    if (( status != 0 )); then
      if [[ $mode == repair && -f $BIN_DIR/vc ]]; then warn "Offline repair: only fixing permissions and the helper commands."
        chmod 755 "$BIN_DIR/vc" 2>/dev/null; install_helpers; return 0
      fi
      return $status
    fi
  fi
  oldv=$(local_ver)
  info "  new version: $REMOTE_VER${oldv:+   installed: $oldv}"
  if [[ -n $oldv && $mode == update ]] && ! ver_gt "$REMOTE_VER" "$oldv"; then
    ok "vc $oldv is already the newest version."
    install_helpers >/dev/null 2>&1
    return 0
  fi
  if ! guard_downgrade "$oldv" "$REMOTE_VER"; then install_helpers >/dev/null 2>&1; return 0; fi
  if [[ -n $oldv && $oldv == "$REMOTE_VER" ]] && ! cmp -s "$src" "$BIN_DIR/vc"; then
    info "  Same version number, different content - your current copy is backed up first."
  fi
  step 3 5 "Installing vc $REMOTE_VER"
  backup_vc || warn "Could not back up the old version."
  put_file "$src" "$BIN_DIR/vc" || { err "Could not write $BIN_DIR/vc"; return 1; }
  step 4 5 "Installing vcman and vcdel"
  install_helpers
  step 5 5 "Verifying"
  if (( ! DRY )); then
    if ! verify_install "$src"; then
      err "The new vc does not start correctly."
      restore_last || rm -f -- "$BIN_DIR/vc"
      return 1
    fi
    ok "vc $REMOTE_VER starts correctly."
    logf "$mode: vc ${oldv:-none} -> $REMOTE_VER (branch $BRANCH)"
    hash -r 2>/dev/null
    if (( TEST )); then post_test || return 1; fi
  fi
  echo
  if [[ -n $oldv && $oldv != "$REMOTE_VER" ]]; then ok "vc updated: $oldv -> $REMOTE_VER"
  elif [[ -n $oldv ]]; then ok "vc $REMOTE_VER reinstalled."
  else ok "vc $REMOTE_VER installed."; fi
  if [[ -n $oldv ]] && ver_gt "$REMOTE_VER" "$oldv"; then show_update_changelog "$oldv" "$REMOTE_VER" "$src"
  elif [[ -z $oldv ]]; then show_update_changelog "" "$REMOTE_VER" "$src"
  fi
  dim "   vc      -> the tool            vcman -> this manager (menu)"
  dim "   vcdel   -> uninstall           by $CREATOR - $WEBSITE"
  in_path || warn "$BIN_DIR is not in your PATH. Add it:  echo 'export PATH=\"$BIN_DIR:\$PATH\"' >> ~/.bashrc && source ~/.bashrc"
  if is_termux && [[ ! -d $HOME/storage/shared ]]; then warn "Storage access is not set up yet: run  termux-setup-storage  and tap Allow."; fi
  return 0
}
install_cmd() {   # do_install + a report when it fails
  do_install "$@" && return 0
  local rc=$?
  fail_report
  return $rc
}
find_local_vc() {   # vc*.sh files in the usual download places, newest first -> LOCAL_FOUND
  local f
  LOCAL_FOUND=()
  while IFS= read -r f; do [[ -n $f ]] && is_vc_file "$f" && LOCAL_FOUND+=("$f"); done < <(
    ls -1t "$HOME"/storage/downloads/vc*.sh "$HOME"/storage/shared/Download/vc*.sh "$PWD"/vc*.sh 2>/dev/null | awk '!seen[$0]++')
}
do_from() {   # $1 file ("" = pick one of the downloaded ones)
  local f=${1:-} i
  f=${f/#\~/$HOME}
  if [[ -z $f ]]; then
    find_local_vc
    (( ${#LOCAL_FOUND[@]} )) || { err "No vc*.sh found in Download. Give the path:  vcman --from /path/to/vc.sh   (storage: termux-setup-storage)"; return 1; }
    echo "vc files on your phone (newest first):"
    for i in "${!LOCAL_FOUND[@]}"; do
      (( i < 9 )) || break
      printf '  %d) v%-7s %s  %s\n' $(( i + 1 )) "$(ver_of_file "${LOCAL_FOUND[i]}")" "$(date -r "${LOCAL_FOUND[i]}" '+%F %H:%M' 2>/dev/null)" "${LOCAL_FOUND[i]##*/}"
    done
    if (( INTERACTIVE && ! ASSUME_YES )); then ask "Which one? [Enter = 1, c = cancel] " 1; else REPLY=1; fi
    [[ $REPLY =~ ^[0-9]+$ ]] && (( REPLY >= 1 && REPLY <= ${#LOCAL_FOUND[@]} )) || { info "Cancelled."; return 0; }
    f=${LOCAL_FOUND[REPLY-1]}
  fi
  [[ -f $f ]] || { err "No such file: $f"; return 1; }
  cp -f -- "$f" "$WORK/vc.new" || { err "Cannot read $f"; return 1; }
  validate_script "$WORK/vc.new" "vc.sh" "VidCompress" || return 1
  is_vc_file "$WORK/vc.new" || { err "That file is not vc."; return 1; }
  REMOTE_VER=$(ver_of_file "$WORK/vc.new")
  info "File: ${f##*/}   version $REMOTE_VER   sha256 $(sha_of "$WORK/vc.new" | cut -c1-12)"
  if [[ -n ${VC_SHA256:-} && $(sha_of "$WORK/vc.new") != "${VC_SHA256,,}" ]]; then err "SHA-256 does not match - NOT installed."; return 1; fi
  install_cmd file
}
do_check() {
  local lv; lv=$(local_ver)
  if ! refresh_latest; then
    if [[ $LATEST_STATE == notfound ]]; then err "vc.sh was not found on GitHub (branch \"$BRANCH\") - check the file name and the branch."; else err "Cannot reach GitHub (offline?)."; fi
    return 2
  fi
  if [[ -z $lv ]]; then info "vc is not installed. Latest version: $LATEST_VER"; return 10; fi
  if [[ $LATEST_STATE == update ]]; then
    info "Update available: $lv -> $LATEST_VER   (run: vcman --update)"
    show_update_changelog "$lv" "$LATEST_VER"
    return 10
  fi
  ok "vc $lv is up to date."; return 0
}
do_rollback() {   # $1 = optional number
  local n=${1:-} i ch f v
  list_backups
  (( ${#BACKUPS[@]} )) || { err "No backups found in $BACKUP_DIR (they are made on every update)."; return 1; }
  if [[ -z $n ]]; then
    echo "Previous versions:"
    for i in "${!BACKUPS[@]}"; do
      f=${BACKUPS[i]}; v=$(ver_of_file "$f")
      printf '  %d) %s   %s   %s\n' $((i + 1)) "${v:-?}" "$(date -r "$f" '+%F %T' 2>/dev/null)" "$(human "$(path_bytes "$f")")"
    done
    (( INTERACTIVE )) || { err "Give a number: vcman --rollback N"; return 1; }
    ask "Restore which one? [1-${#BACKUPS[@]}, Enter = cancel] " ""; n=$REPLY
    [[ -n $n ]] || { info "Cancelled."; return 0; }
  fi
  [[ $n =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#BACKUPS[@]} )) || { err "Invalid choice."; return 1; }
  f=${BACKUPS[n-1]}
  bash -n "$f" 2>/dev/null || { err "That backup is damaged (syntax check failed)."; return 1; }
  confirm "Restore vc $(ver_of_file "$f") ?" y || { info "Cancelled."; return 0; }
  cp -f -- "$f" "$WORK/rollback.sh" || { err "Could not read that backup."; return 1; }
  f=$WORK/rollback.sh          # the rotation below may delete the oldest backup - the one just chosen
  backup_vc
  put_file "$f" "$BIN_DIR/vc" || { err "Could not restore."; return 1; }
  logf "rollback to $(ver_of_file "$f")"
  ok "vc $(ver_of_file "$f") restored."
}
do_deps() {   # $1 group
  local g=${1:-all}
  [[ -x $BIN_DIR/vc ]] || { err "vc is not installed yet. Install it first."; return 1; }
  if [[ $g == ai ]] && ! vc_at_least 3.9.2; then err "The group \"ai\" needs vc 3.9.2 or newer (installed: $(local_ver)). Update vc first."; return 1; fi
  info "Running:  vc --setup $g"
  (( DRY )) && { info "[dry-run] skipped"; return 0; }
  run_vc --setup "$g"
}
do_ai() {   # install | test | delete
  local d=$CONF_DIR/ai
  case $1 in
    delete)
      [[ ${CONF_DIR##*/} == vidcompress && -d $d ]] || { info "There are no AI files."; return 0; }
      confirm "Delete the AI engine, models and build folder ($(human "$(path_bytes "$d")"))?" n || { info "Cancelled."; return 0; }
      (( DRY )) && { info "[dry-run] would delete $d"; return 0; }
      rm -rf -- "$d" && ok "AI files deleted."; return;;
  esac
  [[ -x $BIN_DIR/vc ]] || { err "vc is not installed yet. Install it first."; return 1; }
  vc_at_least 3.8.0 || { err "The AI engine needs vc 3.8.0 or newer. Update vc first."; return 1; }
  (( DRY )) && { info "[dry-run] skipped"; return 0; }
  case $1 in
    install) run_vc --ai-install;;
    test)    run_vc --selftest ai;;
  esac
}
deps_menu() {
  local ch
  echo
  echo "${C_B}Extra tools${C_0}  (installed through  vc --setup)"
  echo " 1) core     ffmpeg, ffprobe, awk, find         (required)"
  echo " 2) w6w      openssl, xz, tar, less             (.w6w vault)"
  echo " 3) perf     util-linux / taskset               (pin to the fast CPU cores)"
  echo " 4) repair   gpac (MP4Box), untrunc             (extra repair for broken MP4)"
  echo " 5) extras   termux-api, termux-tools, file     (notifications, open files)"
  echo " 6) ai       git, cmake, make, clang, curl      (to build the AI engine)"
  echo " a) everything except ai"
  echo " 0) back"
  ask "Choose: " ""; ch=$REPLY
  case ${ch,,} in
    1) do_deps core;; 2) do_deps w6w;; 3) do_deps perf;; 4) do_deps repair;; 5) do_deps extras;; 6) do_deps ai;; a) do_deps all;; *) return 0;;
  esac
}
ai_state() {   # one line: what the AI part of vc looks like on this phone
  local d=$CONF_DIR/ai m n=0
  for m in "$d"/models/*.bin; do [[ -s $m ]] && n=$((n + 1)); done
  if [[ -x $d/bin/vc_sr ]]; then echo "engine ready, $n model(s)"
  elif [[ -s $d/work/inst/lib/libncnn.a ]]; then echo "half built (ncnn done, tool missing)"
  else echo "not installed"; fi
}
ai_menu() {
  local ch
  while true; do
    clear_screen; banner
    row "AI engine" "$(ai_state)"
    [[ -d $CONF_DIR/ai ]] && row "AI files" "$(human "$(path_bytes "$CONF_DIR/ai")")"
    echo
    ui_items "1|Install engine" "2|Test (3 models)" "3|Delete AI files" "0|Back"
    ask "Choose: " ""; ch=$REPLY
    case $ch in
      1) do_ai install; pause;;
      2) do_ai test; pause;;
      3) do_ai delete; pause;;
      0|"") return 0;;
    esac
  done
}

# ------------------------------------------------------------------ status ---
show_status() {
  local lv ff enc="" e name hints=() p cnt fr
  lv=$(local_ver)
  banner
  echo "${C_B}System${C_0}"
  if is_termux; then row "Platform" "Termux on Android $(getprop ro.build.version.release 2>/dev/null)  ($(uname -m))"
  else row "Platform" "$(uname -sm)"; fi
  fr=$(free_bytes "$HOME"); row "Free space" "$(human "$fr")  (home folder)"
  if is_termux; then
    if [[ -d $HOME/storage/shared ]]; then row "Storage" "${C_G}✔ access granted${C_0}"
    else row "Storage" "${C_Y}✘ not set up${C_0}"; hints+=("run  termux-setup-storage  and tap Allow"); fi
  fi
  echo; echo "${C_B}Installation${C_0}"
  if [[ -n $lv ]]; then row "vc" "${C_G}✔ $lv${C_0}  ($BIN_DIR/vc)"
  else row "vc" "${C_R}✘ not installed${C_0}"; hints+=("install vc:  vcman --install"); fi
  if is_mgr_file "$BIN_DIR/vcman"; then row "vcman" "${C_G}✔${C_0} manager"; else row "vcman" "${C_Y}✘ missing${C_0}"; hints+=("run  --repair  to restore vcman / vcdel"); fi
  [[ -x $BIN_DIR/vcdel ]] && row "vcdel" "${C_G}✔${C_0} uninstall shortcut" || row "vcdel" "${C_Y}✘ missing${C_0}"
  in_path && row "PATH" "${C_G}✔${C_0} $BIN_DIR" || { row "PATH" "${C_Y}✘ $BIN_DIR is not in PATH${C_0}"; hints+=("add $BIN_DIR to PATH"); }
  if [[ -n $lv && -n $LATEST_STATE ]]; then
    case $LATEST_STATE in
      update)  row "Latest" "${C_Y}$LATEST_VER - update available${C_0}";;
      current) row "Latest" "${C_G}$LATEST_VER - up to date${C_0}";;
      offline) row "Latest" "${C_D}offline${C_0}";;
      notfound) row "Latest" "${C_Y}vc.sh not found on branch \"$BRANCH\"${C_0}";;
    esac
  fi
  list_backups; row "Backups" "${#BACKUPS[@]} previous version(s)"
  echo; echo "${C_B}Engine${C_0}"
  if command -v ffmpeg >/dev/null 2>&1; then
    ff=$(ffmpeg -version 2>/dev/null | head -1 | awk '{print $3}'); row "ffmpeg" "${C_G}✔ $ff${C_0}"
    e=$(ffmpeg -hide_banner -encoders 2>/dev/null)
    for name in libx265:x265 libx264:x264 libsvtav1:AV1 libvpx-vp9:VP9 libopus:Opus; do
      if grep -q " ${name%%:*} " <<<"$e"; then enc+="${C_G}${name##*:}✔${C_0} "; else enc+="${C_D}${name##*:}✘${C_0} "; fi
    done
    row "Encoders" "$enc"
  else row "ffmpeg" "${C_R}✘ missing${C_0}"; hints+=("install ffmpeg:  vc --setup core"); fi
  command -v ffprobe >/dev/null 2>&1 || row "ffprobe" "${C_R}✘ missing${C_0}"
  row "AI" "$(ai_state)"
  echo; echo "${C_B}Optional tools${C_0}"
  cnt=0
  for p in openssl:".w6w vault" xz:".w6w vault" tar:".w6w vault" MP4Box:"extra MP4 repair" untrunc:"cut-off MP4 repair" taskset:"fast-core pinning" termux-notification:"notifications" termux-open:"open files"; do
    name=${p%%:*}
    if command -v "$name" >/dev/null 2>&1; then printf '  %s✔%s %-20s %s\n' "$C_G" "$C_0" "$name" "${C_D}${p#*:}${C_0}"
    else printf '  %s✘%s %-20s %s\n' "$C_D" "$C_0" "$name" "${C_D}${p#*:}${C_0}"; cnt=$((cnt + 1)); fi
  done
  (( cnt )) && hints+=("missing optional tools:  vcman --deps all")
  echo; echo "${C_B}Your data${C_0}  ($CONF_DIR)"
  if [[ -d $CONF_DIR ]]; then
    row "Size" "$(human "$(path_bytes "$CONF_DIR")")"
    [[ -f $CONF_DIR/settings.conf ]] && row "Settings" "saved" || row "Settings" "${C_D}defaults${C_0}"
    cnt=$(ls -1 "$CONF_DIR/profiles" 2>/dev/null | wc -l | tr -d ' '); row "Profiles" "$cnt"
    [[ -s $CONF_DIR/w6w.key ]] && row ".w6w key" "${C_Y}present${C_0} - needed to open your .w6w vaults, back it up: vc --w6w key export" || row ".w6w key" "${C_D}none${C_0}"
  else row "Folder" "${C_D}not created yet${C_0}"; fi
  echo
  if (( ${#hints[@]} )); then echo "${C_B}Suggestions${C_0}"; for p in "${hints[@]}"; do echo "  • $p"; done
  else ok "Everything looks good."; fi
}

# ------------------------------------------------------------- report / logs ---
REPORT_FILE=""; REPORT_SAVED=""
problem_lines() { tr '\r' '\n' < "$1" | grep -E 'error:|Error:|ERROR|FAIL|failed|undefined|cannot|unable|Unable|fatal|denied|No space|Killed' | tail -n 8 | cut -c1-200; }
mgr_report() {   # -> REPORT_FILE : everything needed to understand a problem, most important first
  local f t='~' dir=$CONF_DIR/logs
  mkdir -p "$dir" 2>/dev/null || dir=$WORK
  REPORT_FILE=$dir/report.txt
  {
    echo "=== VidCompress Manager report ==="
    printf 'manager %s | vc %s | vc sha %s | %(%F %T)T\n' "$MGR_VERSION" "$(local_ver)" "$(sha_of "$BIN_DIR/vc" | cut -c1-12)" -1
    printf 'device: %s %s | Android %s | %s\n' "$(getprop ro.product.manufacturer)" "$(getprop ro.product.model)" "$(getprop ro.build.version.release)" "$(uname -m)"
    printf 'ffmpeg %s | free %s | source %s@%s\n' "$(ffmpeg -version | head -n1 | awk '{print $3}')" "$(human "$(free_bytes "$HOME")")" "$REPO" "$BRANCH"
    printf 'AI: %s\n' "$(ai_state)"
    echo; echo "=== recent warnings and errors ==="
    grep -E ' (ERR|WARN) ' "$JOURNAL" | tail -n 10 | cut -c1-200
    for f in "$WORK/pm.log" "$WORK/curl.err" "$CONF_DIR/ai/install.log" "$CONF_DIR/ai/link.log" "$CONF_DIR/last_run.log" "$CONF_DIR/setup.log" "$LOG_FILE"; do
      [[ -s $f ]] || continue
      echo; echo "=== ${f##*/} - problem lines ==="; problem_lines "$f"
      echo "--- last lines ---"; tr '\r' '\n' < "$f" | tail -n 10 | cut -c1-200
    done
  } 2>/dev/null | { local line; while IFS= read -r line; do printf '%s\n' "${line//"$HOME"/$t}"; done; } > "$REPORT_FILE"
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
  mkdir -p "$dir" || { err "Cannot write to $dir"; return 1; }
  printf -v REPORT_SAVED '%s/vcman-report-%(%Y%m%d-%H%M%S)T.txt' "$dir" -1
  cp -f -- "$REPORT_FILE" "$REPORT_SAVED" || return 1
  ok "Report saved: $REPORT_SAVED"
  command -v termux-media-scan >/dev/null 2>&1 && { timeout 10 termux-media-scan "$REPORT_SAVED" >/dev/null 2>&1 & }
  return 0
}
fsize() { stat -c %s -- "$1" 2>/dev/null || echo 0; }
log_menu() {
  local ch
  while true; do
    clear_screen; banner; echo "${C_B}Logs & reports${C_0}"; echo
    ui_items "1|Copy report" "2|Save report" "3|Share report" "4|Show errors" "5|Manager log" "6|vc log center" "0|Back"
    ask "Choose: " ""; ch=$REPLY
    case $ch in
      1) mgr_report; ui_copy "$REPORT_FILE"; pause;;
      2) mgr_report; report_save; pause;;
      3) mgr_report
         if report_save; then
           command -v termux-open >/dev/null 2>&1 && timeout 30 termux-open --send "$REPORT_SAVED" || warn "Sharing is not available: attach the file from Download/vc-logs."
         fi; pause;;
      4) mgr_report; sed -n '/recent warnings/,$p' "$REPORT_FILE" | head -n 60; pause;;
      5) if [[ -s $LOG_FILE ]]; then tail -n 40 "$LOG_FILE"; else echo "(log is empty)"; fi; pause;;
      6) if vc_at_least 3.9.2; then run_vc --logs; else warn "The vc log center needs vc 3.9.2 or newer."; pause; fi;;
      0|"") return 0;;
    esac
  done
}

# --------------------------------------------------------------- uninstall ---
SKIPPED=0
remove_file() {   # $1 path  $2 check function (only remove files that really are ours)
  local f=$1 chk=${2:-}
  [[ -e $f || -L $f ]] || return 0
  if [[ -n $chk ]] && ! $chk "$f"; then warn "Skipped $f (it is not a VidCompress file)."; SKIPPED=$((SKIPPED + 1)); return 0; fi
  if (( DRY )); then info "[dry-run] would remove $f"; else rm -f -- "$f" && info "  removed $f"; fi
}
is_vcdel_file() { [[ -f $1 ]] && grep -q 'vcman' "$1" 2>/dev/null; }
safe_rm_dir() {   # only folders named like ours, never HOME or /
  local p=$1
  [[ -n $p && $p == /* && $p != / && $p != "$HOME" && $p != "$HOME/" ]] || return 1
  case ${p##*/} in vidcompress|.vc-tmp) ;; *) warn "Refusing to delete $p"; return 1;; esac
  [[ -d $p ]] || return 0
  if (( DRY )); then info "[dry-run] would remove folder $p"; else rm -rf -- "$p" && info "  removed folder $p"; fi
}
clean_config() {   # $1 = keep_key | all
  local mode=$1
  [[ -d $CONF_DIR && ${CONF_DIR##*/} == vidcompress ]] || return 0
  if [[ $mode == all ]]; then safe_rm_dir "$CONF_DIR"; return; fi
  if (( DRY )); then
    info "[dry-run] would remove everything in $CONF_DIR except w6w.key / w6w.key.bak"
  else
    find "$CONF_DIR" -mindepth 1 -maxdepth 1 ! -name 'w6w.key' ! -name 'w6w.key.bak' -exec rm -rf -- {} + 2>/dev/null
    info "  cleaned $CONF_DIR (the .w6w key was kept)"
    rmdir "$CONF_DIR" 2>/dev/null
  fi
}
uninstall_summary() {
  local f n=0 have_key=0
  echo "${C_B}What is installed${C_0}"
  for f in "$BIN_DIR/vc" "$BIN_DIR/vcdel" "$BIN_DIR/vcman" "$HOME/bin/vc"; do [[ -e $f ]] && { row "Command" "$f"; n=$((n + 1)); }; done
  (( n )) || row "Commands" "${C_D}none found in $BIN_DIR${C_0}"
  if [[ -d $CONF_DIR ]]; then
    row "Your data" "$CONF_DIR  ($(human "$(path_bytes "$CONF_DIR")"))"
    [[ -s $CONF_DIR/w6w.key ]] && have_key=1
    list_backups; (( ${#BACKUPS[@]} )) && row "Backups" "${#BACKUPS[@]} old vc version(s)"
  else row "Your data" "${C_D}none${C_0}"; fi
  (( have_key )) && echo "  ${C_Y}⚠ A .w6w device key exists. Without it your .w6w vaults can NEVER be opened again.${C_0}"
  [[ -d $HOME/.vc-tmp ]] && row "Temp" "$HOME/.vc-tmp"
}
run_uninstall() {   # $1: 1 = commands only | 2 = + data (key kept) | 3 = + data and key
  local level=$1
  (( DRY )) && info "${C_B}-- dry run: nothing will be deleted --${C_0}"
  remove_file "$BIN_DIR/vc" is_vc_file
  remove_file "$HOME/bin/vc" is_vc_file         # very old installs
  remove_file "$BIN_DIR/vcdel" is_vcdel_file
  safe_rm_dir "$HOME/.vc-tmp"
  if (( level == 2 )); then clean_config keep_key; fi
  if (( level == 3 )); then clean_config all; fi
  remove_file "$BIN_DIR/vcman" is_mgr_file      # last: this very script
  hash -r 2>/dev/null
  echo
  if (( DRY )); then info "Dry run finished."; return 0; fi
  if (( SKIPPED )); then ok "VidCompress was removed ($SKIPPED file(s) that are not ours were left alone)."; else ok "VidCompress was removed."; fi
  case $level in
    1) dim "   Your settings, profiles and .w6w key are still in $CONF_DIR (reinstall any time).";;
    2) dim "   Settings and logs were deleted. The .w6w key was kept: $CONF_DIR/w6w.key";;
    3) dim "   Everything was deleted, including the .w6w key.";;
  esac
  dim "   Packages such as ffmpeg were not touched. (Menu: Uninstall -> remove helper packages)"
}
remove_packages_menu() {
  local p list=() ch
  is_termux || { warn "Package removal is only offered in Termux. Use your own package manager."; return 0; }
  for p in "${OPT_PKGS[@]}"; do have_pkg "$p" && list+=("$p"); done
  (( ${#list[@]} )) || { info "None of the helper packages are installed."; return 0; }
  echo "${C_B}Helper packages that vc --setup may have installed${C_0}"
  echo "${C_Y}Other apps can use them too. ffmpeg is the biggest one - remove it only if you are sure.${C_0}"
  for p in "${list[@]}"; do
    if confirm "Remove $p ?" n; then
      if (( DRY )); then info "[dry-run] would run: pkg uninstall -y $p"; else pkg uninstall -y "$p" >/dev/null 2>&1 && ok "removed $p" || warn "could not remove $p"; fi
    fi
  done
}
uninstall_menu() {
  local ch typed
  while true; do
    clear_screen; banner; echo "${C_B}Uninstall${C_0}"; echo
    uninstall_summary; echo
    echo " 1) Remove the commands only            (keeps settings, profiles, .w6w key, backups)"
    echo " 2) Remove commands + settings + logs    (keeps the .w6w key)   ${C_G}recommended clean-up${C_0}"
    echo " 3) Remove EVERYTHING incl. the .w6w key (cannot be undone)"
    echo " 4) Remove helper packages (ffmpeg, openssl, gpac ...)"
    echo " 5) Dry run - only show what would be removed"
    echo " 6) Delete only the AI files            (engine, models, build folder)"
    echo " 0) Back"
    ask "Choose: " ""; ch=$REPLY
    case $ch in
      1) if confirm "Remove the vc commands?" n; then run_uninstall 1; exit 0; fi;;
      2) if confirm "Remove the vc commands, settings, profiles, logs and backups? (the .w6w key stays)" n; then run_uninstall 2; exit 0; fi;;
      3) echo "${C_R}This deletes your .w6w device key. Every .w6w vault made with it becomes unreadable.${C_0}"
         if [[ -s $CONF_DIR/w6w.key ]] && confirm "Save a backup copy of the key in your home folder first?" y; then
           ( umask 077; cp -f "$CONF_DIR/w6w.key" "$HOME/w6w.key.backup" ) && ok "Key backup: $HOME/w6w.key.backup"
         fi
         ask "Type DELETE to continue: " ""; typed=$REPLY
         if [[ $typed == DELETE ]]; then run_uninstall 3; exit 0; else info "Cancelled."; pause; fi;;
      4) remove_packages_menu; pause;;
      5) local was=$DRY; DRY=1; run_uninstall 2; DRY=$was; pause;;
      6) do_ai delete; pause;;
      0|"") return 0;;
    esac
  done
}
uninstall_cli() {
  local level=${UN_LEVEL:-1}
  uninstall_summary; echo
  if (( level == 3 )) && (( ! ASSUME_YES )); then err "--purge-key deletes your .w6w key. Add --yes if you really mean it."; return 1; fi
  if (( INTERACTIVE )) && (( ! ASSUME_YES )) && (( ! DRY )) && [[ -z ${UN_LEVEL:-} ]]; then uninstall_menu; return; fi
  if (( ! DRY )) && (( ! ASSUME_YES )) && (( INTERACTIVE )); then confirm "Continue (level $level)?" n || { info "Cancelled."; return 0; }; fi
  if (( ! DRY )) && (( ! ASSUME_YES )) && (( ! INTERACTIVE )); then err "Not a terminal: add --yes to uninstall without questions."; return 1; fi
  run_uninstall "$level"
}

# -------------------------------------------------------------------- menu ---
advanced_menu() {
  local ch b v f
  while true; do
    clear_screen; banner; echo "${C_B}Advanced${C_0}"; echo
    row "Source" "$REPO  (branch: $BRANCH)"
    row "Install dir" "$BIN_DIR"
    row "Data dir" "$CONF_DIR"; echo
    echo " 1) Change the source branch / tag (saved)"
    echo " 2) Verify the installed vc against GitHub (SHA-256)"
    echo " 3) Update this manager (vcman) itself"
    echo " 4) Show the manager log"
    echo " 5) Delete old backups"
    echo " 0) Back"
    ask "Choose: " ""; ch=$REPLY
    case $ch in
      1) ask "Branch or tag name [$BRANCH]: " "$BRANCH"; b=$REPLY
         if [[ $b =~ ^[A-Za-z0-9._/-]+$ ]]; then
           BRANCH=$b; set_raw_base; mkdir -p "$CONF_DIR"; printf 'BRANCH=%s\n' "$BRANCH" > "$MGR_CONF"; ok "Saved. Next install uses: $BRANCH"
         else err "Invalid name."; fi; pause;;
      2) if [[ ! -f $BIN_DIR/vc ]]; then err "vc is not installed."
         elif fetch_vc; then
           info "  installed : $(sha_of "$BIN_DIR/vc")"; info "  on GitHub : $(sha_of "$WORK/vc.new")"
           if cmp -s "$BIN_DIR/vc" "$WORK/vc.new"; then ok "Identical to the current vc.sh on GitHub."; else warn "Different from GitHub (older version, or edited by you)."; fi
         fi; pause;;
      3) f="$WORK/vcman.new"
         if fetch install.sh "$f" && validate_script "$f" "install.sh" '^MGR_VERSION='; then
           v=$(sed -n 's/^MGR_VERSION="\([^"]*\)".*/\1/p' "$f" | head -1)
           if [[ -n $v ]] && ver_gt "$v" "$MGR_VERSION"; then put_file "$f" "$BIN_DIR/vcman" && ok "Manager updated to $v. Restart it: vcman"; exit 0
           else ok "The manager ($MGR_VERSION) is already the newest."; fi
         else err "Could not download the manager."; fi; pause;;
      4) if [[ -s $LOG_FILE ]]; then tail -n 30 "$LOG_FILE"; else echo "(log is empty)"; fi; pause;;
      5) list_backups
         if (( ${#BACKUPS[@]} )) && confirm "Delete ${#BACKUPS[@]} backup(s)?" n; then rm -f -- "${BACKUPS[@]}"; ok "Deleted."; else info "Nothing deleted."; fi; pause;;
      0|"") return 0;;
    esac
  done
}
menu_header() {
  local lv; lv=$(local_ver)
  banner
  if [[ -n $lv ]]; then row "Installed" "vc ${C_B}$lv${C_0}   ($BIN_DIR/vc)"; else row "Installed" "${C_Y}vc is not installed${C_0}"; fi
  case $LATEST_STATE in
    update)  row "Latest" "${C_Y}$LATEST_VER  ←  update available${C_0}";;
    current) row "Latest" "${C_G}$LATEST_VER  (up to date)${C_0}";;
    new)     row "Latest" "$LATEST_VER";;
    offline) row "Latest" "${C_D}offline - could not check${C_0}";;
    notfound) row "Latest" "${C_Y}vc.sh not found on branch \"$BRANCH\" (Advanced -> change branch)${C_0}";;
    *)       row "Latest" "${C_D}not checked${C_0}";;
  esac
  command -v ffmpeg >/dev/null 2>&1 && row "ffmpeg" "${C_G}✔${C_0} $(ffmpeg -version 2>/dev/null | head -1 | awk '{print $3}')" || row "ffmpeg" "${C_R}✘ missing${C_0}"
  (( DRY )) && echo "${C_Y}  dry-run mode: nothing is changed${C_0}"
}
main_menu() {
  local ch label
  (( INTERACTIVE )) || { err "No terminal available for the menu. Use a command, e.g.:  --install  --status  --uninstall --yes"; return 1; }
  info "Checking for updates..."; refresh_latest
  while true; do
    clear_screen; menu_header
    label="Install vc"; [[ -f $BIN_DIR/vc ]] && label="Update vc"
    [[ $LATEST_STATE == update ]] && label="Update vc (new!)"
    ui_sec "VC"
    ui_items "1|$label" "f|From a file" "4|Repair" "5|Roll back" "6|Check updates" "7|Self-test"
    ui_sec "EXTRAS"
    ui_items "2|Extra tools" "i|AI engine" "3|Status" "g|Logs/report"
    ui_sec "MORE"
    ui_items "8|Advanced" "9|Uninstall" "o|Open vc" "0|Quit"
    printf '\n'
    ask " > " ""; ch=$REPLY
    case ${ch,,} in
      1) if [[ -f $BIN_DIR/vc && $LATEST_STATE == current ]] && ! confirm "vc is already the newest version. Reinstall anyway?" n; then :
         else
           TEST=0; [[ -f $BIN_DIR/vc ]] && confirm "Run the quick self-test afterwards? (about a minute)" n && TEST=1
           install_cmd install; TEST=0; refresh_latest
         fi; pause;;
      f) do_from ""; refresh_latest; pause;;
      2) if [[ -x $BIN_DIR/vc ]]; then deps_menu; else err "Install vc first (option 1)."; fi; pause;;
      i) ai_menu;;
      3) clear_screen; show_status; pause;;
      g) log_menu;;
      4) install_cmd repair; refresh_latest; pause;;
      5) do_rollback ""; pause;;
      6) do_check; refresh_latest; pause;;
      7) if [[ -x $BIN_DIR/vc ]]; then ask "Quick test or full test? [Q/f] " "q"
           if [[ ${REPLY,,} == f* ]]; then run_vc --selftest full; else run_vc --selftest; fi
         else err "Install vc first."; fi; pause;;
      8) advanced_menu;;
      9) uninstall_menu;;
      o) if [[ -x $BIN_DIR/vc ]]; then run_vc; else err "vc is not installed."; pause; fi;;
      0|q) break;;
      "") ;;
      *) warn "No menu item '$ch'."; sleep 1;;
    esac
  done
  echo; dim "by $CREATOR - $WEBSITE"
}

# -------------------------------------------------------------------- help ---
usage() {
  cat <<EOF
VidCompress Manager $MGR_VERSION  -  install / update / repair / roll back / uninstall vc

Usage:  vcman [command] [options]        (or:  curl -fsSL <install.sh url> | bash [-s -- options])

Commands:
  (none)             menu in a terminal, quick install when piped
  --menu             open the menu
  --install          install or reinstall vc (+ vcman, vcdel)
  --update           update only if a newer version exists
  --check            check for an update (exit 0 = up to date, 10 = update available, 2 = offline)
  --status           health check (platform, ffmpeg, encoders, tools, your data)
  --from [FILE]      install a vc.sh that is on the phone (no FILE: pick from Download)
  --ai               build the AI engine (vc --ai-install)
  --report           make a problem report, save it to Download and copy it
  --logs             log menu
  --repair           re-download and reinstall everything, fix permissions
  --rollback [N]     restore a previous vc version (backups are made on every update)
  --deps [GROUP]     install extra tools through vc --setup  (all|core|w6w|perf|repair|extras|ai)
  --selftest [full]  run vc --selftest
  --uninstall        remove vc:   --commands-only (default)  keeps your settings and .w6w key
                                  --purge        also deletes settings, profiles, logs, backups (key is kept)
                                  --purge-key    deletes EVERYTHING including the .w6w key (needs --yes)

Options:
  -y, --yes          do not ask questions
  --force            allow installing an older version than the one you have
  --test             run vc's quick self-test after installing; go back if it fails
  --dry-run          show what would happen, change nothing
  --branch NAME      install from another branch or tag (default: $BRANCH)
  --sha256 HASH      refuse the download unless vc.sh has this SHA-256
  -v, --version      manager version        -h, --help   this text

Environment: VC_BRANCH, VC_REPO, VC_RAW_BASE, VC_MIRROR, VC_SHA256, VC_BIN_DIR

Examples:
  curl -fsSL https://raw.githubusercontent.com/$REPO_DEFAULT/main/install.sh | bash
  curl -fsSL https://raw.githubusercontent.com/$REPO_DEFAULT/main/install.sh | bash -s -- --menu
  vcman --update            vcman --status            vcman --rollback 1
  vcman --uninstall --purge --yes
EOF
}

# -------------------------------------------------------------------- main ---
# Everything runs from main(), called on the very last line: a download cut off in the middle does nothing.
main() {
  CMD=""; DEPS=0; DEPS_GROUP=all; ROLLBACK_N=""; SELFTEST_ARG=""; UN_LEVEL=""; FORCE=0; TEST=0; FROM_FILE=""
  while (( $# )); do
    case $1 in
      --menu|menu)                 CMD=menu;;
      --install|install)           CMD=install;;
      --update|update|--upgrade)   CMD=update;;
      --check|check)               CMD=check;;
      --status|status|--doctor|doctor) CMD=status;;
      --repair|repair)             CMD=repair;;
      --rollback|rollback)         CMD=rollback; if [[ ${2:-} =~ ^[0-9]+$ ]]; then ROLLBACK_N=$2; shift; fi;;
      --from|from)                 CMD=from; if [[ -n ${2:-} && ${2:-} != -* ]]; then FROM_FILE=$2; shift; fi;;
      --deps|deps)                 DEPS=1; DEPS_GROUP=all
                                   case ${2:-} in all|core|w6w|perf|repair|extras|ai) DEPS_GROUP=$2; shift;; esac
                                   [[ -z $CMD ]] && CMD=deps;;
      --ai|ai)                     CMD=ai;;
      --report|report)             CMD=report;;
      --logs|logs)                 CMD=logs;;
      --selftest|selftest)         CMD=selftest; if [[ ${2:-} == full || ${2:-} == ai ]]; then SELFTEST_ARG=$2; shift; fi;;
      --uninstall|uninstall|--remove) CMD=uninstall;;
      --commands-only)             UN_LEVEL=1;;
      --purge)                     UN_LEVEL=2;;
      --purge-key)                 UN_LEVEL=3;;
      -y|--yes)                    ASSUME_YES=1;;
      --force)                     FORCE=1;;
      --test)                      TEST=1;;
      --dry-run)                   DRY=1;;
      --branch)                    [[ ${2:-} =~ ^[A-Za-z0-9._/-]+$ ]] || { err "--branch needs a valid name."; exit 1; }
                                   BRANCH=$2; set_raw_base; shift;;
      --sha256)                    [[ ${2:-} =~ ^[0-9A-Fa-f]{64}$ ]] || { err "--sha256 needs a 64-character hash."; exit 1; }
                                   VC_SHA256=$2; shift;;
      -v|--version|--manager-version) echo "VidCompress Manager $MGR_VERSION"; exit 0;;
      -h|--help)                   usage; exit 0;;
      *) err "Unknown option: $1"; echo; usage; exit 1;;
    esac
    shift
  done

  if [[ -z $CMD ]]; then
    if [[ -t 0 ]]; then CMD=menu; else CMD=install; fi     # a terminal gets the menu, a pipe gets the quick install
  fi

  local rc
  case $CMD in
    menu)      main_menu; exit $?;;
    install)   banner; install_cmd install; rc=$?
               if (( rc == 0 && DEPS )); then do_deps "$DEPS_GROUP"; fi
               if (( rc == 0 )); then echo; info "Next:  vc            open the tool"; dim "       vc --setup     install the extra tools (w6w vault, repair ...)"; dim "       vcman          open this manager"; fi
               exit $rc;;
    update)    banner; install_cmd update; exit $?;;
    repair)    banner; install_cmd repair; exit $?;;
    from)      banner; do_from "$FROM_FILE"; exit $?;;
    check)     do_check; exit $?;;
    status)    refresh_latest; show_status; exit 0;;
    rollback)  banner; do_rollback "$ROLLBACK_N"; exit $?;;
    deps)      do_deps "$DEPS_GROUP"; exit $?;;
    ai)        do_ai install; exit $?;;
    report)    mgr_report; report_save; ui_copy "$REPORT_FILE"; exit 0;;
    logs)      if (( INTERACTIVE )); then log_menu; else mgr_report; cat -- "$REPORT_FILE"; fi; exit 0;;
    selftest)  [[ -x $BIN_DIR/vc ]] || { err "vc is not installed."; exit 1; }; run_vc --selftest $SELFTEST_ARG; exit $?;;
    uninstall) banner; uninstall_cli; exit $?;;
  esac
}

FORCE=0; TEST=0
main "$@"
