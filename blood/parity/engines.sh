#!/bin/sh
# Compares browser detection with the Swift original on the apps installed on this Mac.
# Prints counts only, never app names.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
find -L /Applications /System/Applications /System/Volumes/Preboot/Cryptexes/App/System/Applications \
  "$HOME/Applications" -maxdepth 2 -name '*.app' -prune 2>/dev/null > "$work/in" || true
swiftc -parse-as-library -O -o "$work/swift" ../../macos/Sources/AttentionCore/BrowserEngine.swift engines.swift &
(cd .. && blood build zevra.parity.engines.main -o "$work/blood") &
wait
"$work/swift" < "$work/in" > "$work/swift.out"
"$work/blood" < "$work/in" > "$work/blood.out"
paste "$work/swift.out" "$work/blood.out" | awk -F '\t' '
  { total++; seen[$1]++; if ($1 != $2) wrong++ }
  END {
    printf "%d apps: %d chromium, %d webKit, %d other, %d different\n",
      total, seen["chromium"], seen["webKit"], seen["-"], wrong
    exit wrong > 0 || total == 0
  }'
