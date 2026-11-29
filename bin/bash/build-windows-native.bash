#!/usr/bin/env bash
# Build pangea_sdl.exe natively on Windows (MSYS2 MinGW-w64).
#
# One-time prerequisites (in an MSYS2 MINGW64 shell):
#   pacman -S --needed mingw-w64-x86_64-gcc mingw-w64-x86_64-binutils \
#     mingw-w64-x86_64-cmake mingw-w64-x86_64-ninja mingw-w64-x86_64-SDL3
#
# Run from the repo root:
#   bash bin/bash/build-windows-native.bash            -> pangea_sdl.exe (GUI)
#   bash bin/bash/build-windows-native.bash console    -> pangea_sdl_console.exe

set -euo pipefail

APP_FLAG="--app:gui"
OUT="pangea_sdl.exe"
if [[ "${1:-}" == "console" ]]; then
  APP_FLAG="--app:console"
  OUT="pangea_sdl_console.exe"
fi

nim c -d:sdl -d:release "$APP_FLAG" -o:"$OUT" src/pangea.nim

echo "==> built $OUT"
