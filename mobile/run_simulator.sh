#!/usr/bin/env bash

set -euo pipefail

app_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
simulator_name="${1:-${IOS_SIMULATOR_NAME:-iPhone 17 Pro}}"
log_file="${MOBILE_LOG_FILE:-$app_dir/../tmp/mobile-simulator.log}"
# The Rails app at the repository root, on its development port. Set it empty for
# the bundled Phoenix Park fixture instead.
api_base_url="${PASSING_PLACES_API_BASE_URL-http://localhost:3000}"

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter is not on PATH." >&2
  exit 1
fi

if ! command -v xcrun >/dev/null 2>&1; then
  echo "Xcode command-line tools are not installed." >&2
  exit 1
fi

if ! command -v script >/dev/null 2>&1; then
  echo "The script terminal recorder is not installed." >&2
  exit 1
fi

simulator_id="$(
  xcrun simctl list devices available |
    awk -F '[()]' -v name="$simulator_name" \
      'index($0, name " (") { print $2; exit }'
)"

if [[ -z "$simulator_id" ]]; then
  echo "No available iOS simulator named '$simulator_name'." >&2
  echo "Available simulators:" >&2
  xcrun simctl list devices available >&2
  exit 1
fi

if ! xcrun simctl list devices booted |
  awk -v id="$simulator_id" 'index($0, id) { found = 1 } END { exit !found }'; then
  xcrun simctl boot "$simulator_id"
fi

open -a Simulator
xcrun simctl bootstatus "$simulator_id" -b

cd "$app_dir"
mkdir -p "$(dirname -- "$log_file")"
echo "Capturing simulator output in $log_file"
echo "Stories from ${api_base_url:-the bundled fixture}"
exec script -q -F -t 0 "$log_file" flutter run -d "$simulator_id" \
  --dart-define=PASSING_PLACES_API_BASE_URL="$api_base_url"
