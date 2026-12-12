#!/usr/bin/env bash
# Fetch a static FFmpeg with the WHIP muxer into .tools/ffmpeg.
# Only used by the E2E suite, where FFmpeg stands in for OBS (WHIP + stream key).
# Newest release build (nX.Y, not master), verified against the checksum GitHub publishes for the
# asset. BtbN drops old autobuilds and old versions, so a pinned name breaks CI sooner or later.
set -euo pipefail

REPO="BtbN/FFmpeg-Builds"

cd "$(dirname "$0")/.."
if [[ -x .tools/ffmpeg ]] && .tools/ffmpeg -hide_banner -muxers 2>/dev/null | grep -q whip; then
  echo "FFmpeg mit WHIP ist schon da (.tools/ffmpeg)."
  exit 0
fi
[[ "$(uname -m)" == x86_64 ]] || { echo "Nur für x86_64 hinterlegt." >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
AUTH=()
[[ -n "${GITHUB_TOKEN:-}" ]] && AUTH=(-H "Authorization: Bearer $GITHUB_TOKEN")
ASSET="$(curl -fsSL "${AUTH[@]}" "https://api.github.com/repos/$REPO/releases/tags/latest" | python3 -c '
import json, re, sys
found = []
for asset in json.load(sys.stdin)["assets"]:
    m = re.fullmatch(r"ffmpeg-n(\d+)\.(\d+)-latest-linux64-gpl-\1\.\2\.tar\.xz", asset["name"])
    if m:
        found.append((int(m[1]), int(m[2]), asset["name"], asset["digest"].removeprefix("sha256:")))
if not found:
    sys.exit("No FFmpeg release build for linux64 found.")
print(*max(found)[2:])
')"
read -r FILE SHA256 <<<"$ASSET"
curl -fsSL "https://github.com/$REPO/releases/download/latest/$FILE" -o "$TMP/$FILE"
echo "$SHA256  $TMP/$FILE" | sha256sum -c --quiet
mkdir -p .tools
tar -xJf "$TMP/$FILE" -C "$TMP" --wildcards '*/bin/ffmpeg'
mv "$TMP"/*/bin/ffmpeg .tools/ffmpeg
echo "FFmpeg installiert: $(.tools/ffmpeg -hide_banner -version | head -1)"
