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
./pangea tests/words/factorial.words      # run a program file
./pangea italian tests/parole/fattoriale.parole   # Italian mode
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
  stage1/   First contact        (hello, literals, truthiness)
  stage2/   Polish notation      (arithmetic words, nesting)
  stage3/   Variables & scoping  (set/get, $name, name=, increment, namespace)
  stage4/   Control flow         (if/conditional, while/repeat, break/continue)
  stage5/   Defining words       (define_word, @n, return, recursion)
  stage6/   Strings & input      (escapes, concat, to_number, read_text)
  stage7/   Bilingual            (Italian keywords, .parole)
  stage8/   Files & REPL         (! includes, ? help)
  stage9/   Full programs        (FizzBuzz, primality test)
```

Run any lesson from the repo root (after `nimble build`):

```sh
./pangea lessons/stage1/hello.words
./pangea italian lessons/stage7/italiano.parole   # Italian mode
```

Run all lessons — and all tests — with one command:

```sh
bash bin/bash/run-lessons.bash   # or: make lessons
make test                        # all English + Italian tests
```

See [`lessons/README.md`](lessons/README.md) for a progressive written reference
tied to each stage, and [`MANUAL.md`](MANUAL.md) for the full language
reference.

### Progress checklist

#### Stage 1 — First contact (`lessons/stage1/`)
- [x] `hello.words` — `print`, comments, the `#!` shebang, whole-number rendering
- [x] `literals.words` — nil/boolean/number/string values, truthiness, `not`

#### Stage 2 — Polish notation (`lessons/stage2/`)
- [x] `arithmetic.words` — `add`/`subtract`/`multiply`/`divide`/`modulus`, nested prefix expressions, negatives

#### Stage 3 — Variables & scoping (`lessons/stage3/`)
- [x] `variables.words` — `set`/`get`/`increment`, `$name`/`name=` sugar, per-call frames

#### Stage 4 — Control flow (`lessons/stage4/`)
- [x] `conditionals.words` — `if`, comparisons, `conditional` (multi-way)
- [x] `loops.words` — `while`, `repeat`, `break`/`continue`/`return`

#### Stage 5 — Defining words (`lessons/stage5/`)
- [x] `functions.words` — `define_word`, `@n`/`argument`, `return`, multi-arg words
- [x] `recursion.words` — self-recursion: factorial and Fibonacci

#### Stage 6 — Strings & input (`lessons/stage6/`)
- [x] `strings.words` — escapes, `concat`
- [x] `input.words` — `to_number`, `read_text`

#### Stage 7 — Bilingual (`lessons/stage7/`)
- [x] `italiano.parole` — Italian keywords, sugar in Italian

#### Stage 8 — Files & REPL (`lessons/stage8/`)
- [x] `includes.words` (+ `lib/square.words`) — `!` file includes
- [x] `help.words` — `?` vocabulary listing

#### Stage 9 — Full programs (`lessons/stage9/`)
- [x] `fizzbuzz.words` — helper word + loop + `conditional`
- [x] `prime.words` — trial division with early `return`

All stages (1–9) are complete. 🎉

## Traits conserved from the original

- A **single self-explicative file** (`src/pangea.nim`, stdlib only).
- The **`phraseLength` + `evaluateWord`** recursive evaluator — no parser and
  no AST; adding a feature means adding a `wordDefinitions` entry.
- **Bilingual** (English / Italian) via a table-driven `tr()`.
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
- `tests/` — runnable examples (`.words` English, `.parole` Italian).
- [`games/`](games/) — graphical SDL3 games written in Pangea itself.

## Games (SDL3)

With the optional SDL3 binding you can write graphical programs — and whole
games — in Pangea itself. [`games/`](games/) ports the raw-FFI SDL3 examples
from [arkenidar/nim_sdl](https://github.com/arkenidar/nim_sdl):

- `games/grid.words` — checkerboard.
- `games/snake.words` — classic Snake.
- `games/tetris.words` — classic Tetris.

```sh
nimble sdl                       # build with SDL3 (or: nim c -d:sdl src/pangea.nim)
./pangea_sdl games/snake.words
```

## Test

```sh
bash bin/bash/test-nim-english.bash
bash bin/bash/test-nim-italian.bash
```

All 16 canonical tests produce byte-for-byte identical output to the Lua
reference.

## License

MIT — see [LICENSE](LICENSE).
