#!/usr/bin/env bash
# Renders website/banner/banner.html to docs/media/banners/<package>.webp,
# the image at the top of each README. Needs Google Chrome, cwebp (brew
# install webp), python3, and a network connection for the fonts. Run from
# anywhere:
#
#   website/banner/build.sh                every banner
#   website/banner/build.sh durable_queue  one banner
#
# The banners say 160 / 160 pub points. Check that still holds before
# rendering: https://pub.dev/packages/durable_queue/score
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
[[ -x "$chrome" ]] || { echo "Google Chrome not found; set CHROME to its path" >&2; exit 1; }
command -v cwebp >/dev/null || { echo "cwebp not found: brew install webp" >&2; exit 1; }
out="$root/docs/media/banners"
mkdir -p "$out"
only="${1:-}"

banner() { # package, line, features separated by |, other text for the pill
  [[ -z "$only" || "$only" == "$1" ]] || return 0
  local query profile
  query=$(python3 -c 'import sys, urllib.parse as u; print(u.urlencode(dict(zip(("name", "line", "features", "pill"), sys.argv[1:]))))' "$@")
  profile=$(mktemp -d)
  "$chrome" --headless=new --user-data-dir="$profile" --hide-scrollbars \
    --default-background-color=00000000 --force-device-scale-factor=2 \
    --window-size=1200,340 --virtual-time-budget=8000 \
    --screenshot="$profile/banner.png" \
    "file://$root/website/banner/banner.html?$query" >/dev/null 2>&1
  cwebp -quiet -q 90 -alpha_q 100 "$profile/banner.png" -o "$out/$1.webp"
  rm -rf "$profile"
  echo "docs/media/banners/$1.webp"
}

banner durable_queue "Persistent task queue for Flutter and Dart" \
  "Offline requests|Retries|Workflows|Uploads|Crash recovery"
banner durable_queue_sqlite "SQLite storage for a Flutter task queue" \
  "Transactions|Indexed queries|Mobile, desktop and web"
banner durable_queue_drift "The task queue in your drift database" \
  "No second database|Transactions|Mobile, desktop and web"
banner durable_queue_hive "Hive storage for a Flutter task queue" \
  "Built on hive_ce|Survives restarts|Mobile, desktop and web"
banner durable_queue_encryption "Encrypted storage for a Flutter task queue" \
  "AES-256-GCM|Key rotation|Wraps any storage"
banner durable_queue_dio "Offline Dio requests with retries" \
  "Retry rules|Retry-After|Idempotency keys|Per-host limits"
banner durable_queue_flutter "Flutter widgets for a persistent task queue" \
  "App lifecycle|Task and progress builders|Queue inspector"
banner durable_queue_connectivity "Tasks that wait while the device is offline" \
  "No attempts used|Reachability probe|Starts when back online"
banner durable_queue_transfer "Uploads that finish after the app is closed" \
  "Uploads|Downloads|HTTP requests|Retries|Pause and resume"
banner durable_queue_workmanager "Run the queue while the app is away" \
  "Android and iOS|Built on Workmanager|Lease shared with the app"
# New: say 160 / 160 once pub.dev has scored it.
banner durable_queue_devtools "See your task queue in Flutter DevTools" \
  "Tasks|Failures|Workflow graph|Live activity" "DEVTOOLS EXTENSION  •  MIT LICENSE"
