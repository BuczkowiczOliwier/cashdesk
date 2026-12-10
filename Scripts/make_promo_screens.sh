#!/usr/bin/env bash
# Generates the promo screenshots of CashDesk 1.2 (Debug build, demo data in memory only).
# Your real database, backups and notifications are not touched.
# Output: ~/Library/Containers/pl.cashdesk.app/Data/Documents/CashDesk-Promo/*.png (2880 × 1800)
# The first run asks for Screen Recording permission (System Settings → Privacy & Security);
# allow it, then run the script again for Retina captures with real materials.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
xcodebuild -scheme CashDesk -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$ROOT/build/Promo" build | tail -3
APP="$ROOT/build/Promo/Build/Products/Debug/CashDesk.app"
# -ownerName only for this launch (argument domain – nothing is saved in your settings).
open -n "$APP" --args -CashDeskPromoScreens -ownerName "Kamil Nowicki"
echo "CashDesk is running in promo mode – Finder shows the images after about 15 s."
