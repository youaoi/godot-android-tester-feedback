#!/usr/bin/env bash
# Makes tester-guide.<language>.png from guide.<language>.html: render.sh en
# CHROME is a Chromium-based browser, if it is not found by itself.
set -euo pipefail
cd "$(dirname "$0")"
language="${1:?Usage: render.sh <language>}"
page="$PWD/guide.$language.html"
picture="$PWD/tester-guide.$language.png"
[ -f "$page" ] || { echo "Not found: $page" >&2; exit 1; }
if [ -z "${CHROME:-}" ]; then
	for name in google-chrome chromium chromium-browser microsoft-edge \
			"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
			"/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge" \
			"/Applications/Chromium.app/Contents/MacOS/Chromium"; do
		if command -v "$name" > /dev/null; then CHROME="$name"; break; fi
	done
fi
[ -n "${CHROME:-}" ] || { echo "No browser found. Set CHROME to Chrome, Edge or Chromium." >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
address="${page//%/%25}"
address="${address//#/%23}"
address="${address//\?/%3F}"
address="${address// /%20}"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --user-data-dir="$work/profile" \
	--window-size=1080,2340 --virtual-time-budget=3000 --screenshot="$work/picture.png" "file://$address" 2> "$work/log" || true
[ -s "$work/picture.png" ] || { cat "$work/log" >&2; echo "The browser did not make a picture." >&2; exit 1; }
mv "$work/picture.png" "$picture"
echo "$picture"
