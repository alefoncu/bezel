#!/bin/bash
# Captures app screens with sample data. Usage: scripts/capture.sh <app> <outdir> <light|dark> [screens...]
# Needs Screen Recording permission for the terminal.
app="$1"; out="$2"; look="$3"; shift 3
screens=("$@")
[ ${#screens[@]} -eq 0 ] && screens=(today watches list dream care documents insights timing search empty detail-overview detail-value detail-care detail-files detail-dream sheet-add sheet-edit sheet-timing sheet-service sheet-valuation sheet-reminder sheet-wear sheet-dream sheet-compare)
mkdir -p "$out"
here="$(cd "$(dirname "$0")" && pwd)"
tool="${TMPDIR:-/tmp}/bezel-windows"
[ -x "$tool" ] || swiftc "$here/windows.swift" -o "$tool"
for s in "${screens[@]}"; do
  BEZEL_SCREEN="$s" "$app/Contents/MacOS/Bezel" -AppleLanguages '(es)' -AppleLocale es_ES -settings.appearance "$look" \
    -settings.showMenuBarItem NO -ApplePersistenceIgnoreState YES >/dev/null 2>&1 &
  pid=$!
  sleep ${WAIT:-6}
  rect=$("$tool" $pid) && screencapture -x -R"$rect" "$out/$s-$look.png" || echo "no window: $s"
  kill $pid 2>/dev/null; wait $pid 2>/dev/null
done
