#!/bin/bash
# Upload a built ISO edition to the GitHub Release for a tag (after ./build-aftergrid.sh).
#   ./release.sh v1.1            uploads out/parts/*.part + out/latest.json (+ checksums)
# Needs the GitHub CLI logged in (gh auth login). Run once per edition you build; latest.json
# collects every edition, so build lite/standard/full first, then run this once.
set -euo pipefail
REPO=Meet-James-App-Dev/aftergrid-releases     # private: buyers get files via getaftergrid.com
TAG="${1:?usage: ./release.sh <tag, e.g. v1.1>}"
OUT="$(cd "$(dirname "$0")" && pwd)/out"
[ -f "$OUT/latest.json" ] || { echo "no out/latest.json: run ./build-aftergrid.sh first"; exit 1; }
gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1 || gh release create "$TAG" --repo "$REPO" --title "Aftergrid ${TAG#v}" --notes "Run AftergridUSBMaker.exe."
( cd "$OUT/parts" && sha256sum *.part > "$OUT/SHA256SUMS-parts.txt" )
cp "$(dirname "$0")/build/config/includes.chroot/usr/share/aftergrid/catalog.json" "$OUT/catalog.json"   # the packs USB Maker offers
gh release upload "$TAG" --repo "$REPO" "$OUT"/parts/*.part "$OUT/latest.json" "$OUT/latest.txt" "$OUT/catalog.json" "$OUT/SHA256SUMS-parts.txt" "$OUT"/*.iso.sha256 --clobber
echo "Done. getaftergrid.com serves it to buyers; check /admin/aftergrid for \"Release live\"."
