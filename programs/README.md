# Programs (SDL3)

Example `.words` programs that use the **optional SDL3 binding** of Pangea.
They are ports of the raw-FFI SDL3 games in
[arkenidar/nim_sdl](https://github.com/arkenidar/nim_sdl) into the Pangea
language itself — the whole game logic (snake body, board, rotation, bag
randomizer, line clear, scoring) is written in Pangea words, on top of a small
set of generic SDL primitives.

| File           | What it is                                                        |
|----------------|-------------------------------------------------------------------|
| `en/grid.words` / `it/griglia.parole` / `zh/grid.words`    | Checkerboard — the "hello world" of the SDL binding. |
| `en/snake.words` / `it/serpente.parole` / `zh/snake.words` | Classic Snake (wrap-around, food, score in the window title). |
| `en/tetris.words` / `it/tetris.parole` / `zh/tetris.words` | Classic Tetris (7 pieces, 7-bag, rotation + wall kicks, ghost piece, line clear + scoring). |

## Build

SDL3 must be installed as a static library and headers, e.g.
`/usr/local/lib/libSDL3.a` and `/usr/local/include/SDL3` (see the
[nim_sdl](https://github.com/arkenidar/nim_sdl) docs for building SDL3 from
source).

```sh
nimble sdl                        # or: nim c -d:sdl src/pangea.nim -o:pangea_sdl
```

The default `nimble build` stays stdlib-only — the entire SDL binding lives
behind `-d:sdl`, so a plain build has no SDL dependency.

## Run

```sh
./pangea_sdl programs/en/grid.words
./pangea_sdl programs/en/snake.words
./pangea_sdl programs/en/tetris.words
```

## Localized versions

The programs are localized. Italian and Chinese versions live alongside the
English originals; the `.parole` extension selects Italian, and a `# lang: zh`
header + `! "zh.dictionary"` selects Chinese:

```sh
./pangea_sdl programs/it/griglia.parole
./pangea_sdl programs/it/serpente.parole
./pangea_sdl programs/it/tetris.parole
./pangea_sdl programs/zh/grid.words
./pangea_sdl programs/zh/snake.words
./pangea_sdl programs/zh/tetris.words
```

In a localized program every keyword, helper word, variable name, SDL word and
string literal is translated — including the SDL binding itself, which is
localized through the same dictionaries as the rest of the language (e.g.
`sdl_init` → `sdl_avvia` / `初始化`, `sdl_create_window` → `sdl_crea_finestra` /
`创建窗口`, `sdl_key_left` → `sdl_tasto_sinistra` / `左键`).

## Controls

- **grid** — Esc or the window close button quits.
- **snake** — arrow keys steer; Space / Enter / R restart on game over; Esc quits.
- **tetris** — Left / Right move; Down soft-drop; Up / X rotate clockwise;
  Z rotate counter-clockwise; Space hard-drop (or restart when over);
  R / Enter restart on game over; Esc quits.

## Headless smoke test

The SDL3 **dummy** video driver lets the games run without a display. It
auto-posts an `SDL_EVENT_QUIT` after about a second, which the games handle and
exit on:

```sh
SDL_VIDEODRIVER=dummy timeout 3 ./pangea_sdl programs/en/grid.words
```

`timeout` bounds the run (the dummy driver's teardown can spin, so a non-zero
exit code is expected); the check is simply that the game starts and runs its
loop without an error.

## Windows (.exe) cross-compilation

You can build a self-contained, console-less `pangea_sdl.exe` for Windows 11
from this Linux (Debian) checkout and test it under Wine.

### One-time prerequisites

```sh
sudo apt-get install gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64 cmake ninja-build wine
```

### 1. Cross-compile SDL3 for Windows (once)

SDL3 is linked **statically**, so it must be built for Windows first and
installed into the mingw sysroot:

```sh
make sdl3-win    # or: bash bin/bash/sdl3-windows.bash
```

This downloads SDL3 3.4.20, cross-compiles it with `x86_64-w64-mingw32-gcc`,
and installs `libSDL3.a` + headers under `/usr/x86_64-w64-mingw32/`.

### 2. Build `pangea_sdl.exe`

```sh
make sdl-win     # or: nimble sdl_win, or: bash bin/bash/build-windows.bash
```

This runs `nim c -d:sdl -d:release --os:windows --cpu:amd64 --app:gui
--gcc.exe:x86_64-w64-mingw32-gcc --gcc.linkerexe:x86_64-w64-mingw32-gcc
-o:pangea_sdl.exe src/pangea.nim`. The `--app:gui` flag (gcc `-mwindows`)
produces a **GUI-subsystem** executable, so no console window is shown.

The result is **self-contained**: SDL3 is statically linked, and the only
imported DLLs are Windows system DLLs — no `SDL3.dll` is needed beside the
`.exe`.

### 3. Run by drag-and-drop

Drop a `.words` or `.parole` file onto `pangea_sdl.exe`. Windows launches the
exe with the file's path as its argument and pangea runs it — `.parole` files
select Italian, and a `# lang:` header selects any other language.

### 4. Test with Wine

```sh
SDL_VIDEODRIVER=dummy wine pangea_sdl.exe programs/en/grid.words       # English
SDL_VIDEODRIVER=dummy wine pangea_sdl.exe programs/it/serpente.parole  # Italian
```

For debugging, build the console variant (`bash bin/bash/build-windows.bash
console` → `pangea_sdl_console.exe`) so the banner and any errors are visible.
Verify self-containment and the GUI subsystem with:

```sh
x86_64-w64-mingw32-objdump -p pangea_sdl.exe | grep 'DLL Name'   # only system DLLs
file pangea_sdl.exe   # -> PE32+ ... (GUI) x86-64
```

## Native Windows 11 build

You can also build `pangea_sdl` *on* Windows 11 itself (MSYS2 MinGW-w64, no
Wine and no SDL source build).

### Prerequisites

```sh
pacman -S --needed mingw-w64-x86_64-gcc mingw-w64-x86_64-binutils \
  mingw-w64-x86_64-cmake mingw-w64-x86_64-ninja mingw-w64-x86_64-SDL3
```

This puts `gcc` and `objdump` on `PATH` and installs
`/mingw64/lib/libSDL3.a` and `/mingw64/include/SDL3` (SDL 3.4.20).

### Build

```sh
nim c -d:sdl -d:release --app:gui -o:pangea_sdl.exe src/pangea.nim
nim c -d:sdl -d:release --app:console -o:pangea_sdl_console.exe src/pangea.nim
```

`--app:gui` produces a self-contained, console-less `pangea_sdl.exe` for
drag-and-drop; the console variant is handy for debugging and headless tests.

Or use the convenience script: `bash bin/bash/build-windows-native.bash` (pass
`console` for the console variant).

### Test (headless)

`programs/en/smoke.words` opens a window, creates a renderer, draws and presents one
frame, then tears down and quits — no display, game loop or `timeout` needed:

```sh
SDL_VIDEODRIVER=dummy ./pangea_sdl_console.exe programs/en/smoke.words
# -> true 0 1   (sdl_init, window handle, renderer handle)  ...then exits 0
```

### Verify

```sh
objdump -p pangea_sdl.exe | grep 'DLL Name'   # only system DLLs — no SDL3.dll
objdump -p pangea_sdl.exe | grep Subsystem     # 00000002 (Windows GUI)
```

SDL3 is linked statically, so the `.exe` is self-contained: drop a `.words` or
`.parole` file onto `pangea_sdl.exe` to run it (`.parole` switches to Italian
automatically).

## Termux (Android)

Pangea also builds natively in [Termux](https://termux.dev/) (Android — and,
hostable on Windows 11). SDL3 links **dynamically** via `-d:sdlDyn` against the
Termux prefix, so no hardcoded library path is assumed.

### Build

```sh
pkg install nim cmake ninja clang   # one-time prerequisites
make termux                         # or: bash bin/bash/build-termux.bash
```

This builds SDL3 from source into `$PREFIX`, then builds `./pangea` (stdlib) and
`./pangea_sdl` (SDL3).

### Run

```sh
SDL_VIDEODRIVER=dummy ./pangea_sdl programs/en/grid.words      # headless
SDL_VIDEODRIVER=dummy ./pangea_sdl programs/it/serpente.parole # Italian
```

Install [Termux:X11](https://github.com/termux/termux-x11) for a real window
(the X11 video driver is used automatically when available).

## Implementation notes

- SDL handles (window / renderer) are ordinary integers; grid positions are
  2-element lists `[col, row]` built with the `list` type.
- Pangea's `if` has arity 3, so a one-armed condition is written
  `if condition { then } pass`.
- `tetris.words` uses a simplified wall-kick (a few horizontal/vertical offsets)
  rather than the full SRS kick tables, and shows score / lines / level in the
  window title (no font/text rendering), matching the nim_sdl approach.
