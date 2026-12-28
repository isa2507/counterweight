#!/bin/bash
# Веб-сборка в build/web. Движок (wasm) сжимается и режется на части.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web && mkdir -p build/web
timeout 100 godot --headless --export-release Web build/web/index.html </dev/null 2>&1 | grep -iE 'error|fail' || true
cd build/web
gzip -9 -c index.wasm > e.gz && rm index.wasm
TOTAL=$(stat -c %s e.gz)
split -b 4M -d e.gz engine_ --additional-suffix=.bin && rm e.gz
PARTS=$(ls engine_*.bin | sed 's/.*/"&"/' | paste -sd,)
sed -i "s|/\*PARTS\*/\[\]/\*\*/|[$PARTS]|; s|/\*TOTAL\*/1/\*\*/|$TOTAL|" index.html
rm -f *.import; ls -la
