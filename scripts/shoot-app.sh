#!/usr/bin/env bash
# 抓取鸿蒙真机截图 + 布局，输出到 preview/harmony/<tag>.*
# 用法: scripts/shoot-app.sh <tag> [--no-launch]
set -euo pipefail

HDC="${HDC:-../tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe}"
BUNDLE="${BUNDLE:-com.sskwh.roosterdefense}"
OUT="${OUT:-../preview/harmony}"
TAG="${1:-shot}"
mkdir -p "$OUT"

if [ "${2:-}" != "--no-launch" ]; then
  "$HDC" shell "aa force-stop $BUNDLE" >/dev/null 2>&1 || true
  "$HDC" shell "aa start -b $BUNDLE -a EntryAbility" >/dev/null 2>&1 || true
  sleep 6
fi

"$HDC" shell "snapshot_display -f /data/local/tmp/$TAG.jpeg" >/dev/null
"$HDC" file recv "/data/local/tmp/$TAG.jpeg" "$OUT/$TAG.jpeg" >/dev/null
echo "$OUT/$TAG.jpeg"
