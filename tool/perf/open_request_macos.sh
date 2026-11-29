#!/bin/bash
# macOS: time from an "open this file" request (what Finder sends; here `open -a`) while the app is running
# until the document is shown (its first frame drawn). PLAN.md §2 "실행 중일 때 파일 열기 요청 → 표시".
#
#   flutter build macos --release -t tool/perf/app_perf_main.dart
#   tool/perf/open_request_macos.sh "build/macos/Build/Products/Release/Daylight Notebook.app" [runs]
#
# Test files (1 MB and 10 MB of Dart-like text) go to the system temp folder. The probe app keeps its data in a
# temp folder and its settings in memory (app_perf_main.dart).
set -euo pipefail
APP="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
RUNS="${2:-5}"
EXE="$APP/Contents/MacOS/$(defaults read "$APP/Contents/Info" CFBundleExecutable)"
DIR="${TMPDIR:-/tmp}/daylight_notebook_open_perf"
mkdir -p "$DIR"
LOG="$DIR/open.log"
rm -f "$LOG"
now_us() { python3 -c 'import time; print(int(time.time() * 1e6))'; }
make_file() { # size_mb path
  [ -f "$2" ] && return
  python3 - "$1" "$2" <<'PY'
import sys
size, path = int(sys.argv[1]) * 1024 * 1024, sys.argv[2]
block = "class Item {\n  final int value = 1; // a usual line of code\n  // 한글 주석도 섞는다\n}\n\n"
with open(path, "w", encoding="utf-8") as f:
    f.write(block * (size // len(block.encode()) + 1))
PY
}
make_file 1 "$DIR/open_1mb.dart"
make_file 10 "$DIR/open_10mb.dart"

DN_PERF="open=$LOG" "$EXE" >/dev/null 2>&1 &
PID=$!
trap 'kill $PID 2>/dev/null || true' EXIT
for _ in $(seq 1 300); do grep -q ready "$LOG" 2>/dev/null && break; sleep 0.1; done
sleep 1

echo "| file | run | request → shown ms |"
echo "|---|---|---|"
for size in 1 10; do
  for run in $(seq 1 "$RUNS"); do
    # A fresh copy each time: the app would switch to an already open tab instead of reading it again.
    FILE="$DIR/req_${size}mb_${run}.dart"
    cp "$DIR/open_${size}mb.dart" "$FILE"
    BEFORE=$(wc -l < "$LOG")
    START=$(now_us)
    open -a "$APP" "$FILE"
    for _ in $(seq 1 600); do [ "$(wc -l < "$LOG")" -gt "$BEFORE" ] && break; sleep 0.005; done
    SHOWN=$(tail -1 "$LOG" | cut -d' ' -f1)
    echo "| ${size} MB | $run | $(( (SHOWN - START) / 1000 )) |"
    sleep 1
  done
done
rm -f "$DIR"/req_*.dart
