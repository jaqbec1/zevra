#!/bin/sh
# Compares the Blood capture rules with the Swift original on synthetic addresses.
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
python3 addresses.py > "$work/in"
swiftc -parse-as-library -O -o "$work/swift" ../../macos/Sources/AttentionCore/Observation.swift accept.swift &
(cd .. && blood build zevra.parity.main -o "$work/blood") &
wait
"$work/swift" < "$work/in" > "$work/swift.out"
"$work/blood" < "$work/in" > "$work/blood.out"
paste "$work/in" "$work/swift.out" "$work/blood.out" | sort -u | awk -F '\t' '
  { total++; if ($2 != "-") accepted++ }
  $2 == $3 { next }
  # The port refuses percent escapes in host names; Foundation decodes them.
  $3 == "-" && $1 ~ /^[^\/]*\/\/[^\/?#]*%/ { stricter++; next }
  # Foundation escapes a query twice when it contains a raw bracket: %26 becomes %2526.
  $1 ~ /\?[^#]*[][]/ && $2 ~ /%25/ { twice++; next }
  { wrong++; if (wrong <= 25) print "DIFFERENT: " $0 }
  END {
    printf "%d addresses, %d accepted by Swift, %d refused only by Blood, %d escaped twice by Swift, %d different\n",
      total, accepted, stricter, twice, wrong
    exit wrong > 0
  }'
