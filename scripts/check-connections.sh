#!/bin/bash
set -euo pipefail
export TMPDIR=/tmp
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -f "$out/check"; rmdir "$out"' EXIT
for mode in INTERNAL_TESTFLIGHT RELEASE DEBUG; do
  for test in StartupTests AddressTests NavigationTests; do
    swiftc -D "$mode" ios/HiveMobile/Connections.swift ios/HiveMobile/MapNavigation.swift "scripts/$test.swift" -o "$out/check"
    "$out/check"
    echo "$mode $test OK"
  done
done
