#!/bin/sh
# Start a real Apple application with our Foundation functions bound over Apple's
# (macOS only, needs a GUI session), show how many calls ours served, quit it.
# Usage: run-app-interposed.sh [App name] [screenshot.png]   (default: Calculator)
APP=${1:-Calculator}
SHOT=$2
D=$(cd "$(dirname "$0")/.." && pwd)/build/libpearFoundationFunctions.dylib
[ -f "$D" ] || { echo "build it first: make interpose"; exit 1; }
BIN="/System/Applications/$APP.app/Contents/MacOS/$APP"
OUT=$(mktemp -t pear-app)
PEAR_INTERPOSE_REPORT=1 DYLD_INSERT_LIBRARIES=$D "$BIN" > "$OUT" 2>&1 &
sleep 8
[ -n "$SHOT" ] && screencapture -x "$SHOT"
osascript -e "tell application \"$APP\" to quit" >/dev/null 2>&1
sleep 3
pgrep -x "$APP" >/dev/null && { echo "$APP still running"; pkill -x "$APP"; }
grep "pear-interpose" "$OUT"
HITS=$(grep -c "pear-interpose" "$OUT")
echo "$APP: $HITS of our functions were called"
rm -f "$OUT"
[ "$HITS" -gt 0 ]
