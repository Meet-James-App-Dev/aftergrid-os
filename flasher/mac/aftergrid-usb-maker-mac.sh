#!/bin/bash
# Aftergrid USB Maker for Mac (Apple Silicon or Intel): puts Aftergrid on a USB stick to boot on a PC.
# Buyers run the command from their purchase email / download page (getaftergrid.com):
#   bash <(curl -fsSL https://getaftergrid.com/aftergrid/mac/<download code>)
# The site serves this script with BASE below pointed at that buyer's download folder
# (getaftergrid.com/aftergrid/file/<code>). Keep the default BASE string exactly as is:
# the site looks for it to make that substitution.
# Downloads the latest Aftergrid release straight onto the stick (about 7 GB; no extra disk space needed),
# then reads the stick back and checks every byte. Uses only tools built into macOS (bash 3.2 compatible).
# Packs (Wikipedia, maps, offline AI...) are added on first start: Aftergrid desktop -> Get More.
#
# Testing on any OS: AFTERGRID_TEST_DISK=/path/to/file pretends that file is the USB stick.
set -u
BASE="${AFTERGRID_URL:-https://github.com/Meet-James-App-Dev/aftergrid-os/releases/latest/download}"
TEST="${AFTERGRID_TEST_DISK:-}"
BS=4194304                                     # 4 MiB
B=$'\033[1m'; D=$'\033[2m'; A=$'\033[33m'; R=$'\033[31m'; G=$'\033[32m'; N=$'\033[0m'
say(){ printf '%s\n' "$*"; }
die(){ printf '\n%s✗ %s%s\n' "$R" "$*" "$N" >&2; exit 1; }
ask(){ local a; if [ -n "${AFTERGRID_TEST_DISK:-}" ]; then printf '%s' "$1" >&2; IFS= read -r a; else printf '%s' "$1" >/dev/tty; IFS= read -r a </dev/tty; fi; printf '%s' "$a"; }
gb(){ awk -v b="$1" 'BEGIN{printf "%.1f GB", b/1e9}'; }
TMP=$(mktemp -d "${TMPDIR:-/tmp}/aftergrid.XXXXXX") || die "Couldn't make a temporary folder."
trap 'rm -rf "$TMP"' EXIT

say ""; say "${B}AFTERGRID${N}  USB Maker for Mac ${D}(makes a stick to start a PC from)${N}"; say ""
[ "$(uname)" = Darwin ] || [ -n "$TEST" ] || die "This is the Mac version. On Windows use AftergridUSBMaker.exe; on Linux: cat parts | sudo dd of=/dev/sdX."

# ---- 1. which Aftergrid ----------------------------------------------------------------------
curl -fsSL --retry 3 "$BASE/latest.txt" -o "$TMP/latest.txt" || die "Couldn't get Aftergrid. Check the internet connection, and use the command from your purchase email (getaftergrid.com)."
EDS=(); while IFS=$'\t' read -r kind id title size sha; do
  [ "$kind" = edition ] && EDS+=("$id"$'\t'"$title"$'\t'"$size"$'\t'"$sha")
done < "$TMP/latest.txt"
[ ${#EDS[@]} -gt 0 ] || die "No Aftergrid edition is published yet."
PICK=$((${#EDS[@]} - 1))
if [ ${#EDS[@]} -gt 1 ]; then
  say "${B}Which Aftergrid?${N}"; i=1; for e in "${EDS[@]}"; do IFS=$'\t' read -r id title size sha <<<"$e"; say "  $i) $title  ($(gb "$size"))"; i=$((i+1)); done
  n=$(ask "Number [${#EDS[@]}]: "); [ -z "$n" ] && n=${#EDS[@]}
  case "$n" in *[!0-9]*|"") die "Not a number.";; esac; [ "$n" -ge 1 ] && [ "$n" -le ${#EDS[@]} ] || die "No such choice."; PICK=$((n-1))
fi
IFS=$'\t' read -r ED TITLE SIZE SHA <<<"${EDS[$PICK]}"
SHA=$(printf '%s' "$SHA" | tr 'A-F' 'a-f')
PARTS=(); PSIZES=(); while IFS=$'\t' read -r kind id url psize; do
  [ "$kind" = part ] && [ "$id" = "$ED" ] && { case "$url" in http*) ;; *) url="$BASE/$url";; esac; PARTS+=("$url"); PSIZES+=("$psize"); }
done < "$TMP/latest.txt"
say "Aftergrid: ${B}$TITLE${N}  ($(gb "$SIZE"), ${#PARTS[@]} pieces)"; say ""

# ---- 2. which stick --------------------------------------------------------------------------
if [ -n "$TEST" ]; then
  DISK=test; RAW="$TEST"; DSIZE=$(wc -c < "$TEST" | tr -d ' '); DNAME="test file $TEST"
else
  say "${B}1. Plug in the USB stick${N} (16 GB or larger). ${R}Everything on it will be erased.${N}"
  ask "   Press Return when it's plugged in. " >/dev/null; say ""
  LIST=(); for d in $(diskutil list external physical 2>/dev/null | awk '/^\/dev\/disk[0-9]+/{print $1}'); do
    info=$(diskutil info "$d"); bytes=$(printf '%s\n' "$info" | sed -n 's/.*Disk Size:.*(\([0-9]*\) Bytes).*/\1/p' | head -1)
    name=$(printf '%s\n' "$info" | sed -n 's/^ *Media Name: *//p' | head -1); proto=$(printf '%s\n' "$info" | sed -n 's/^ *Protocol: *//p' | head -1)
    internal=$(printf '%s\n' "$info" | sed -n 's/^ *Device Location: *//p' | head -1)
    [ "$internal" = Internal ] && continue
    LIST+=("${d#/dev/}"$'\t'"${bytes:-0}"$'\t'"${name:-USB drive}"$'\t'"${proto:-}")
  done
  [ ${#LIST[@]} -gt 0 ] || die "No USB stick found. Plug one in and run this again."
  say "${B}2. Pick the stick${N}"; i=1
  for l in "${LIST[@]}"; do IFS=$'\t' read -r d bytes name proto <<<"$l"; say "   $i) $d   $(gb "$bytes")   $name ${D}$proto${N}"; i=$((i+1)); done
  n=1; [ ${#LIST[@]} -gt 1 ] && n=$(ask "   Number: ")
  case "$n" in *[!0-9]*|"") die "Not a number.";; esac; [ "$n" -ge 1 ] && [ "$n" -le ${#LIST[@]} ] || die "No such choice."
  IFS=$'\t' read -r DISK DSIZE DNAME PROTO <<<"${LIST[$((n-1))]}"; RAW="/dev/r$DISK"
fi
[ "$DSIZE" -ge "$SIZE" ] || die "This stick is too small: $(gb "$DSIZE"). Aftergrid needs at least $(gb "$SIZE") (16 GB or larger)."
awk -v s="$DSIZE" 'BEGIN{exit !(s>600e9)}' && { c=$(ask "   $(gb "$DSIZE") looks like an external hard drive, not a USB stick. Really erase it? (yes/no) "); [ "$c" = yes ] || die "Nothing was changed."; }
say ""; say "   ${R}Everything on $DISK ($(gb "$DSIZE"), $DNAME) will be erased.${N}"
c=$(ask "   Type ${B}$DISK${N} to continue: "); [ "$c" = "$DISK" ] || die "That didn't match $DISK. Nothing was changed."

# ---- 3. write --------------------------------------------------------------------------------
SUDO=sudo; [ -n "$TEST" ] && SUDO=
if [ -z "$TEST" ]; then
  say ""; say "${D}Your Mac password is needed to write to the stick (it won't show as you type).${N}"
  sudo -v || die "Administrator permission is needed to write to a USB stick."
  ( while true; do sudo -n true 2>/dev/null; sleep 50; done ) & KEEP=$!; trap 'kill $KEEP 2>/dev/null; rm -rf "$TMP"' EXIT
  diskutil unmountDisk "/dev/$DISK" >/dev/null || die "macOS wouldn't let go of the stick. Close any window showing it and try again."
fi
say ""; say "${B}3. Writing${N} ${D}(downloads and writes at the same time; about 15–40 minutes)${N}"
START=$(date +%s)
{
  i=0; for url in "${PARTS[@]}"; do
    f="$TMP/piece"; want=${PSIZES[$i]}; i=$((i+1)); rm -f "$f"
    for try in 1 2 3 4 5 6 7 8; do
      curl -fsSL --retry 5 --retry-delay 5 -C - -o "$f" "$url" 2>/dev/null
      [ "$(wc -c < "$f" 2>/dev/null | tr -d ' ')" = "$want" ] && break
      [ $try = 8 ] && { echo fail > "$TMP/failed"; exit 1; }
      sleep $((try * 5))
    done
    cat "$f"; rm -f "$f"
    printf '\r   %d of %d pieces written · %d min   ' "$i" "${#PARTS[@]}" $(( ($(date +%s) - START) / 60 )) >&2
  done
} | tee >(shasum -a 256 | cut -d' ' -f1 > "$TMP/sha") | $SUDO dd of="$RAW" ibs=1048576 obs=$BS conv=notrunc 2>"$TMP/dd.log"   # obs: always whole blocks (raw Mac disks reject partial sectors)
DDRC=${PIPESTATUS[2]}; say ""
[ -f "$TMP/failed" ] && die "The download kept failing. Check the internet connection and run this again (it starts over)."
[ "$DDRC" = 0 ] || die "Writing to the stick failed: $(tail -1 "$TMP/dd.log"). The stick may be faulty or was unplugged."
sync
for i in $(seq 1 60); do [ -s "$TMP/sha" ] && break; sleep 1; done
[ "$(cat "$TMP/sha")" = "$SHA" ] || die "The download arrived damaged (fingerprint mismatch). Run this again."
say "   ${G}✓${N} Written in $(( ($(date +%s) - START) / 60 )) min. The download was complete and undamaged."

# ---- 4. check every byte -----------------------------------------------------------------------
[ -z "$TEST" ] && diskutil unmountDisk "/dev/$DISK" >/dev/null 2>&1
say "${B}4. Checking every byte on the stick${N} ${D}(a few minutes)${N}"
GOT=$($SUDO dd if="$RAW" bs=$BS count=$(( (SIZE + BS - 1) / BS )) 2>/dev/null | head -c "$SIZE" | shasum -a 256 | cut -d' ' -f1)
[ "$GOT" = "$SHA" ] || die "The stick doesn't read back what was written. It's probably faulty: try another stick."
[ -z "$TEST" ] && diskutil eject "/dev/$DISK" >/dev/null 2>&1
say "   ${G}✓${N} Every byte checked."
say ""
say "${G}${B}Done. The stick is ready.${N} ${D}(If macOS says the disk isn't readable, click Ignore or Eject: that's normal, it's a PC disk now.)${N}"
say ""
say "To start a PC from it: plug it in, restart, and press the boot-menu key right away:"
say "   F12 Dell / Lenovo / Acer · F9 HP · F8 ASUS · F11 MSI · Esc on others. Pick the USB stick."
say "Then on the Aftergrid desktop: ${B}Get More${N} adds Wikipedia, maps, the offline AI and more to the stick."
