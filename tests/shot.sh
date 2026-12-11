#!/usr/bin/env bash
# Render the composition with the test harness: tests/shot.sh [out.png] [ONLY=id]
cd "$(dirname "$0")/.." || exit 1
python3 build.py --plugins >/dev/null || exit 1
PLACE="$(cat build/plugins/placement.json)" DENNO="$PWD" OUT="${1:-/tmp/denno-desk.png}" \
    timeout 40 qs -p tests/desk-harness 2>&1 | grep -E "HARNESS|ERROR|error|TypeError|ReferenceError|qrc|file://" | grep -v "Qt 6.12" | head -30
