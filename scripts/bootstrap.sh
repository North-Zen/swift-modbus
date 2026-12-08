#!/usr/bin/env bash
# Fetch/build open62541 from Conan Center and emit pkg-config files into ./.conan
set -euo pipefail
cd "$(dirname "$0")/.."
conan profile detect --exist-ok >/dev/null
conan install . --output-folder=.conan --build=missing -s build_type=Release
echo
echo "Done. Now run:  source scripts/env.sh && swift build"
