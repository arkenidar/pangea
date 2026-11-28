#!/usr/bin/env bash
# Cross-compile pangea_sdl.exe for Windows.
#
# By default it builds a GUI-subsystem executable (no console window), suitable
# for drag-and-drop of .words/.parole files. Pass `console` to build a console
# variant for debugging under Wine.
#
# Prerequisite: SDL3 static lib in the mingw sysroot
#               (bash bin/bash/sdl3-windows.bash, once).
# Run from the repo root.
#
#   bash bin/bash/build-windows.bash            -> pangea_sdl.exe      (GUI)
#   bash bin/bash/build-windows.bash console    -> pangea_sdl_console.exe (console)

set -euo pipefail

MINGW_GCC="${MINGW_GCC:-x86_64-w64-mingw32-gcc}"

APP_FLAG="--app:gui"
OUT="pangea_sdl.exe"
if [[ "${1:-}" == "console" ]]; then
  APP_FLAG="--app:console"
  OUT="pangea_sdl_console.exe"
fi

nim c -d:sdl -d:release --os:windows --cpu:amd64 "$APP_FLAG" \
  --gcc.exe:"$MINGW_GCC" --gcc.linkerexe:"$MINGW_GCC" \
  -o:"$OUT" src/pangea.nim

echo "==> built $OUT"
