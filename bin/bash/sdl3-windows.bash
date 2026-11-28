#!/usr/bin/env bash
# Cross-compile SDL3 for Windows (mingw-w64) and install it into the mingw
# sysroot, so `pangea_sdl.exe` can link it statically.
#
# One-time prerequisite for `make sdl-win` / `bash bin/bash/build-windows.bash`.
# Run from the repo root. Requires cmake, ninja and sudo.
#
#   bash bin/bash/sdl3-windows.bash

set -euo pipefail

SDL_VERSION="${SDL_VERSION:-3.4.20}"
SDL_URL="https://github.com/libsdl-org/SDL/archive/refs/tags/release-${SDL_VERSION}.tar.gz"
PREFIX="${SDL_WINDOWS_PREFIX:-/usr/x86_64-w64-mingw32}"
BUILD_DIR="$(mktemp -d)"

echo "==> downloading SDL ${SDL_VERSION}"
curl -fsSL "$SDL_URL" -o "$BUILD_DIR/sdl.tar.gz"
tar xf "$BUILD_DIR/sdl.tar.gz" -C "$BUILD_DIR"
SRC_DIR="$(echo "$BUILD_DIR"/SDL-release-*)"

echo "==> configuring (cross-compile for Windows)"
cmake -S "$SRC_DIR" -B "$BUILD_DIR/build" -G Ninja \
  -DCMAKE_SYSTEM_NAME=Windows \
  -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc \
  -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++ \
  -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DSDL_SHARED=OFF -DSDL_STATIC=ON \
  -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF

echo "==> building"
cmake --build "$BUILD_DIR/build" -j"$(nproc)"

echo "==> installing into $PREFIX (requires sudo)"
sudo cmake --install "$BUILD_DIR/build"

echo "==> done: $PREFIX/lib/libSDL3.a"
rm -rf "$BUILD_DIR"
