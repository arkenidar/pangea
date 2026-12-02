#!/usr/bin/env bash
# Build pangea (stdlib + SDL3) natively in Termux (Android).
#
# One-time prerequisites (in Termux):
#   pkg install nim cmake ninja clang
#
# Run from the repo root:
#   bash bin/bash/build-termux.bash
#
# SDL3 is built from source into the Termux prefix and linked dynamically via
# `-d:sdlDyn`. Games run headless with SDL_VIDEODRIVER=dummy; install Termux:X11
# for a real window.

set -euo pipefail

SDL_VERSION="${SDL_VERSION:-3.4.20}"
SDL_URL="https://github.com/libsdl-org/SDL/archive/refs/tags/release-${SDL_VERSION}.tar.gz"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"

# 1. Build SDL3 from source into the Termux prefix (once).
if [[ -f "$PREFIX/lib/libSDL3.so" || -f "$PREFIX/lib/libSDL3.a" ]]; then
  echo "==> SDL3 already installed in $PREFIX"
else
  echo "==> building SDL ${SDL_VERSION} for Termux"
  BUILD_DIR="$(mktemp -d)"
  curl -fsSL "$SDL_URL" -o "$BUILD_DIR/sdl.tar.gz"
  tar xf "$BUILD_DIR/sdl.tar.gz" -C "$BUILD_DIR"
  SRC_DIR="$(echo "$BUILD_DIR"/SDL-release-*)"
  cmake -S "$SRC_DIR" -B "$BUILD_DIR/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DSDL_SHARED=ON -DSDL_STATIC=OFF \
    -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
  cmake --build "$BUILD_DIR/build"
  cmake --install "$BUILD_DIR/build"
  rm -rf "$BUILD_DIR"
fi

# 2. Build the stdlib-only interpreter.
nimble build

# 3. Build the SDL3-enabled interpreter (dynamic link to $PREFIX/lib).
nim c -d:sdl -d:sdlDyn -o:pangea_sdl src/pangea.nim

echo "==> built ./pangea and ./pangea_sdl"
echo "==> headless test: SDL_VIDEODRIVER=dummy ./pangea_sdl programs/en/grid.words"
