#!/usr/bin/env bash

# Builds a release against a server and uploads it to TestFlight.
#
#   ./mobile/upload_testflight.sh [build-number]
#
# The server is the Rails app at the repository root, at https://passingplaces.app;
# set PASSING_PLACES_API_BASE_URL for another (https). The app's bundle id is
# dark_drive's, so a build replaces dark_drive's for its testers.
#
# It signs and uploads as the Apple account signed in to Xcode. To use an App
# Store Connect API key instead, set ASC_KEY_ID and ASC_ISSUER_ID, with the key
# at ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
# Each upload needs a higher build number; it defaults to the minute in UTC.

set -euo pipefail

app_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
build_number="${1:-$(date -u +%Y%m%d%H%M)}"
api_base_url="${PASSING_PLACES_API_BASE_URL:-https://passingplaces.app}"
archive="$app_dir/build/ios/archive/Runner.xcarchive"

auth=(-allowProvisioningUpdates)
if [[ -n "${ASC_KEY_ID:-}" ]]; then
  key_path="${ASC_KEY_PATH:-$HOME/.appstoreconnect/private_keys/AuthKey_$ASC_KEY_ID.p8}"
  if [[ ! -f "$key_path" ]]; then
    echo "No API key at $key_path." >&2
    exit 1
  fi
  auth+=(
    -authenticationKeyPath "$key_path"
    -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "${ASC_ISSUER_ID:?Set ASC_ISSUER_ID}"
  )
fi

cd "$app_dir"

# Nobody signs in, and the server keeps no record of where a tester has been.
flutter build ios --release --config-only \
  --build-number="$build_number" \
  --dart-define=PASSING_PLACES_API_BASE_URL="$api_base_url"

xcodebuild archive \
  -workspace ios/Runner.xcworkspace \
  -scheme Runner \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$archive" \
  "${auth[@]}"

xcodebuild -exportArchive \
  -archivePath "$archive" \
  -exportOptionsPlist ios/ExportOptions.plist \
  -exportPath "$app_dir/build/ios/testflight" \
  "${auth[@]}"

echo "Uploaded build $build_number. It appears in TestFlight once Apple has processed it."
