#!/usr/bin/env bash
# Build the two ready-to-copy archives from the single widget source.
#   dhtlm.zip         ETHOS (X20/X20S): copy dhtlm/ into SD:/scripts/
#   dhtlm-edgetx.zip  EdgeTX (TX16S):   copy SCRIPTS/ and WIDGETS/ to the SD card root
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
mkdir -p "$tmp/ethos/dhtlm" "$tmp/edgetx/SCRIPTS/DHTLM"
cp scripts/dhtlm/main.lua LICENSE "$tmp/ethos/dhtlm/"
cp scripts/dhtlm/main.lua edgetx/SCRIPTS/DHTLM/edgetx.lua "$tmp/edgetx/SCRIPTS/DHTLM/"
cp -R edgetx/WIDGETS "$tmp/edgetx/"
cp LICENSE "$tmp/edgetx/SCRIPTS/DHTLM/"
rm -f dhtlm.zip dhtlm-edgetx.zip
(cd "$tmp/ethos" && zip -qrX "$OLDPWD/dhtlm.zip" dhtlm)
(cd "$tmp/edgetx" && zip -qrX "$OLDPWD/dhtlm-edgetx.zip" SCRIPTS WIDGETS)
rm -rf "$tmp"
echo "built dhtlm.zip dhtlm-edgetx.zip"
