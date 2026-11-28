# Package

version       = "0.1.0"
author        = "Dario Cangialosi (Lua original); Nim port"
description   = "Pangea/Pang -- a Polish-notation programming language (Nim port)"
license       = "MIT"
srcDir        = "src"

# Dependencies

requires "nim >= 2.0.0"

# Build the interpreter binary

bin           = @["pangea"]

# Build the interpreter with optional SDL3 support (`nimble sdl`).
# SDL3 must be installed (static lib + headers, e.g. /usr/local).

task sdl, "Build with SDL3 support (links libSDL3)":
  exec "nim c -d:sdl -o:pangea_sdl src/pangea.nim"

task sdl-win, "Cross-compile pangea_sdl.exe for Windows (mingw-w64)":
  exec "nim c -d:sdl -d:release --os:windows --cpu:amd64 --app:gui --gcc.exe:x86_64-w64-mingw32-gcc --gcc.linkerexe:x86_64-w64-mingw32-gcc -o:pangea_sdl.exe src/pangea.nim"
