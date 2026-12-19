#!/bin/sh
# Build libs/_limbusledger.dll: LimbusLedger's glue plus the whole nui library, one static 32-bit DLL.
#
#   MSYS2 MINGW32 window:  sh /c/path/to/Windower4/addons/LimbusLedger/plugin/build.sh
#   Linux / WSL:           sudo apt install g++-mingw-w64-i686, then  sh plugin/build.sh
#
# Unload the addon first (//lua unload limbusledger): the game locks a loaded DLL.
set -e
cd "$(dirname "$0")"
if [ -n "$NUI_GXX" ]; then GXX="$NUI_GXX"
elif command -v i686-w64-mingw32-g++ >/dev/null 2>&1; then GXX=i686-w64-mingw32-g++
else GXX=g++; fi
mkdir -p ../libs
"$GXX" -std=c++17 -O2 -m32 -shared -Wall -Wextra -Inui \
    LimbusLedgerModule.cpp nui/*.cpp exports.def \
    -o ../libs/_limbusledger.dll -s -static -static-libgcc -static-libstdc++
echo "built libs/_limbusledger.dll"
