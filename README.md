# Pangea / Pang — Nim port

A **beautifully simple, self-explicative** programming language: Polish
(prefix) notation where *everything* — literals, operators, control flow,
functions — is a **word** with an **arity**. This is a faithful Nim port of
[arkenidar/pangea](https://github.com/arkenidar/pangea) (originally written in
Lua), keeping its most beautiful traits and adding a few tasteful ones.

## Quick start

```sh
nimble build                              # compiles src/pangea.nim → ./pangea
echo 'print add 5 6' | ./pangea           # → 11
./pangea tests/en/factorial.words         # run a program file (English)
./pangea tests/it/fattoriale.parole       # Italian (extension selects it)
./pangea tests/zh/hello.words             # Chinese
```

## Hello world

```
print "hello world"
```

## The language's signature example (recursive factorial)

```
define_word "factorial" 1
  if equal 0 argument 1
    1
    multiply argument 1 factorial add -1 argument 1

print factorial 3        # → 6
```

## Learning path (lessons)

Progressive, heavily-commented example programs live under [`lessons/`](lessons/),
grouped by stage — the same structure used by
[nim-learning-nim-language-system](https://github.com/arkenidar/nim-learning-nim-language-system)
to teach Nim. Each file is self-contained and runnable.

```
lessons/
  en/stage1..9/  English curriculum (first contact → full programs)
  it/            Italian lesson
  zh/            Chinese lesson
```

Run any lesson from the repo root (after `nimble build`):

```sh
./pangea lessons/en/stage1/hello.words
./pangea lessons/it/italiano.parole      # Italian (extension selects it)
./pangea lessons/zh/hello.words          # Chinese
```

Run all lessons — and all tests — with one command:

```sh
bash bin/bash/run-lessons.bash   # or: make lessons
make test                        # all English + Italian + Chinese tests
```

See [`lessons/README.md`](lessons/README.md) for a progressive written reference
tied to each stage, and [`MANUAL.md`](MANUAL.md) for the full language
reference.

### Progress checklist

#### Stage 1 — First contact (`lessons/en/stage1/`)
- [x] `hello.words` — `print`, comments, the `#!` shebang, whole-number rendering
- [x] `literals.words` — nil/boolean/number/string values, truthiness, `not`

#### Stage 2 — Polish notation (`lessons/en/stage2/`)
- [x] `arithmetic.words` — `add`/`subtract`/`multiply`/`divide`/`modulus`, nested prefix expressions, negatives

#### Stage 3 — Variables & scoping (`lessons/en/stage3/`)
- [x] `variables.words` — `set`/`get`/`increment`, `$name`/`name=` sugar, per-call frames

#### Stage 4 — Control flow (`lessons/en/stage4/`)
- [x] `conditionals.words` — `if`, comparisons, `conditional` (multi-way)
- [x] `loops.words` — `while`, `repeat`, `break`/`continue`/`return`

#### Stage 5 — Defining words (`lessons/en/stage5/`)
- [x] `functions.words` — `define_word`, `@n`/`argument`, `return`, multi-arg words
- [x] `recursion.words` — self-recursion: factorial and Fibonacci

#### Stage 6 — Strings & input (`lessons/en/stage6/`)
- [x] `strings.words` — escapes, `concat`
- [x] `input.words` — `to_number`, `read_text`

#### Locales (`lessons/it/`, `lessons/zh/`)
- [x] `it/italiano.parole` — Italian keywords, sugar in Italian
- [x] `zh/hello.words` — Chinese keywords, full-width strings

#### Stage 8 — Files & REPL (`lessons/en/stage8/`)
- [x] `includes.words` (+ `lib/square.words`) — `!` file includes
- [x] `help.words` — `?` vocabulary listing

#### Stage 9 — Full programs (`lessons/en/stage9/`)
- [x] `fizzbuzz.words` — helper word + loop + `conditional`
- [x] `prime.words` — trial division with early `return`

All stages (1–9) are complete. 🎉

## Traits conserved from the original

- A **single self-explicative file** (`src/pangea.nim`, stdlib only).
- The **`phraseLength` + `evaluateWord`** recursive evaluator — no parser and
  no AST; adding a feature means adding a `wordDefinitions` entry.
- **Multi-locale** (English canonical + Italian + Chinese) via runtime
  mapping-include dictionaries (`.dictionary`).
- Polish notation, `$name` / `name=` / `@i` / `{ }` sugar, quoted strings with
  escapes, `#` comments, file includes (`!`), and a REPL.

## Additions over the original

- New words: `subtract`, `divide`, `concat`, `less`, `less_equal`, `greater_equal`.
- A `list` value type and words (`list`, `push`, `pop`, `len`, `get_at`,
  `set_at`, `insert`) plus `random` — the "array" half of Lua tables that the
  port had dropped, needed by the games below.
- An **optional** SDL3 binding (behind `-d:sdl`) exposing SDL as words.
- Nicer error messages (with source line numbers), a typed `Value`, and
  exception-based control flow.

## Docs

- **[MANUAL.md](MANUAL.md)** — the full manual.
- **[lessons/](lessons/)** — progressive, commented learning path (stages 1–9).
- `docs/` — the original HTML documentation.
- `tests/` — runnable examples, grouped by language (`tests/en`, `tests/it`, `tests/zh`).
- `languages/` — locale dictionaries (`it.dictionary`, `zh.dictionary`, …).
- [`programs/`](programs/) — graphical SDL3 programs written in Pangea itself.

## Programs (SDL3)

With the optional SDL3 binding you can write graphical programs — and whole
games — in Pangea itself. [`programs/`](programs/) ports the raw-FFI SDL3
examples from [arkenidar/nim_sdl](https://github.com/arkenidar/nim_sdl):

- `programs/en/grid.words` — checkerboard.
- `programs/en/snake.words` — classic Snake.
- `programs/en/tetris.words` — classic Tetris.
- `programs/it/`, `programs/zh/` — the same programs translated.

```sh
nimble sdl                       # build with SDL3 (or: nim c -d:sdl src/pangea.nim)
./pangea_sdl programs/en/snake.words
```

## Test

```sh
bash bin/bash/test-nim-english.bash
bash bin/bash/test-nim-italian.bash
bash bin/bash/test-nim-zh.bash
```

All canonical English/Italian tests produce byte-for-byte identical output to
the Lua reference.

## License

MIT — see [LICENSE](LICENSE).
