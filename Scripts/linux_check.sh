#!/usr/bin/env bash
# Compiles Models/Services/Utilities and runs CashDeskTests on Linux (Docker, swift:6.0),
# swapping SwiftData for a small in-memory stub. Usage: Scripts/linux_check.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHECK="$ROOT/Scripts/LinuxCheck"
rm -rf "$CHECK/Build" && mkdir -p "$CHECK/Build/CashDesk" "$CHECK/Build/CashDeskTests"
python3 "$ROOT/Scripts/linux_preprocess.py" "$ROOT" "$CHECK/Build"
docker run --rm -v "$CHECK":/pkg -w /pkg swift:6.0-noble \
  bash -c "swift build --build-tests -Xswiftc -warnings-as-errors 2>&1 | grep -v '^\[' | awk '!seen[\$0]++' | head -${HEAD:-80}; swift test --skip-build 2>&1 | tail -${TAIL:-40}"
