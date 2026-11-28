# Games (SDL3)

Example `.words` programs that use the **optional SDL3 binding** of Pangea.
They are ports of the raw-FFI SDL3 games in
[arkenidar/nim_sdl](https://github.com/arkenidar/nim_sdl) into the Pangea
language itself — the whole game logic (snake body, board, rotation, bag
randomizer, line clear, scoring) is written in Pangea words, on top of a small
set of generic SDL primitives.

| File           | What it is                                                        |
|----------------|-------------------------------------------------------------------|
| `grid.words` / `griglia.parole`    | Checkerboard — the "hello world" of the SDL binding. |
| `snake.words` / `serpente.parole`  | Classic Snake (wrap-around, food, score in the window title). |
| `tetris.words` / `tetris.parole`   | Classic Tetris (7 pieces, 7-bag, rotation + wall kicks, ghost piece, line clear + scoring). |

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
./pangea_sdl games/grid.words
./pangea_sdl games/snake.words
./pangea_sdl games/tetris.words
```

## Italian versions

The games are bilingual. Italian translations live alongside the English
originals; the `.parole` extension selects Italian automatically (no flag
needed):

```sh
./pangea_sdl games/griglia.parole
./pangea_sdl games/serpente.parole
./pangea_sdl games/tetris.parole
```

In Italian mode every keyword, helper word, variable name, SDL word and string
literal is translated — including the SDL binding itself, which is registered
through the same `tr()` table as the rest of the language (e.g. `sdl_init` →
`sdl_avvia`, `sdl_create_window` → `sdl_crea_finestra`, `sdl_key_left` →
`sdl_tasto_sinistra`).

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
SDL_VIDEODRIVER=dummy timeout 3 ./pangea_sdl games/grid.words
```

`timeout` bounds the run (the dummy driver's teardown can spin, so a non-zero
exit code is expected); the check is simply that the game starts and runs its
loop without an error.

## Implementation notes

- SDL handles (window / renderer) are ordinary integers; grid positions are
  2-element lists `[col, row]` built with the `list` type.
- Pangea's `if` has arity 3, so a one-armed condition is written
  `if cond { then } pass`.
- `tetris.words` uses a simplified wall-kick (a few horizontal/vertical offsets)
  rather than the full SRS kick tables, and shows score / lines / level in the
  window title (no font/text rendering), matching the nim_sdl approach.
