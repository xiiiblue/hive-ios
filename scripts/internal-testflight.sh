#!/bin/bash
set -euo pipefail
export TMPDIR=/tmp
cd "$(dirname "$0")/.."
team=${DEVELOPMENT_TEAM:?请设置DEVELOPMENT_TEAM}
number=${1:?请提供构建号}
[[ "$number" =~ ^[1-9][0-9]*$ && "$team" =~ ^[A-Z0-9]{10}$ ]] || exit 2
d="$PWD/dist/testflight"
mkdir -p "$d"
out=$(mktemp -d "$d/internal-$number.XXXXXXXX")
echo "$out"
info="$out/Info.plist"
plutil -replace NSAppTransportSecurity -json '{"NSAllowsArbitraryLoads":true,"NSAllowsArbitraryLoadsInWebContent":true,"NSAllowsLocalNetworking":true}' -o "$info" ios/HiveMobile/Info.plist
plutil -insert 'UISupportedInterfaceOrientations~ipad' -json '["UIInterfaceOrientationPortrait","UIInterfaceOrientationPortraitUpsideDown","UIInterfaceOrientationLandscapeLeft","UIInterfaceOrientationLandscapeRight"]' "$info"
plutil -create xml1 "$out/Upload.plist"
plutil -insert teamID -string "$team" "$out/Upload.plist"
plutil -insert method -string app-store-connect "$out/Upload.plist"
plutil -insert destination -string upload "$out/Upload.plist"
plutil -insert testFlightInternalTestingOnly -bool YES "$out/Upload.plist"
plutil -insert manageAppVersionAndBuildNumber -bool NO "$out/Upload.plist"
plutil -insert signingStyle -string automatic "$out/Upload.plist"
xcodebuild -project ios/HiveMobile.xcodeproj -scheme HiveMobile -configuration Release \
  -destination generic/platform=iOS -derivedDataPath "$d/build" -archivePath "$out/Internal.xcarchive" \
  DEVELOPMENT_TEAM="$team" CURRENT_PROJECT_VERSION="$number" CODE_SIGNING_ALLOWED=NO \
  SWIFT_ACTIVE_COMPILATION_CONDITIONS=INTERNAL_TESTFLIGHT INFOPLIST_FILE="$info" archive
