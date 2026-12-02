# Pangea / Pang — Manual

The complete manual for the **Nim port** of Pangea/Pang, a Polish-notation
(prefix) programming language. It covers the language itself, the
interpreter's inner workings, and what the Nim port keeps, changes, or adds
relative to the original Lua implementation.

## Table of contents

1. [What is Pangea/Pang?](#1-what-is-pangeapang)
2. [Building and running](#2-building-and-running)
3. [The one idea: words with arity](#3-the-one-idea-words-with-arity)
4. [How evaluation works](#4-how-evaluation-works)
5. [Values and truthiness](#5-values-and-truthiness)
6. [The complete word reference](#6-the-complete-word-reference)
7. [Syntax sugar](#7-syntax-sugar)
8. [String literals and escapes](#8-string-literals-and-escapes)
9. [Comments](#9-comments)
10. [Variables and scoping](#10-variables-and-scoping)
11. [Control flow](#11-control-flow)
12. [Defining words (functions)](#12-defining-words-functions)
13. [File includes](#13-file-includes)
14. [The REPL](#14-the-repl)
15. [Errors and messages](#15-errors-and-messages)
16. [Locales](#16-locales)
17. [The Nim port: adaptations from Lua](#17-the-nim-port-adaptations-from-lua)
18. [Words added by the port](#18-words-added-by-the-port)
19. [Testing](#19-testing)
20. [License](#20-license)
21. [Optional SDL3 binding](#21-optional-sdl3-binding)

---

## 1. What is Pangea/Pang?

Pangea/Pang is a tiny language built for learning and experimentation. Its one
real idea is that **a program is a flat list of words**, and every word knows
how many following words it consumes (its *arity*) and what to do with them.
Consequently the interpreter needs no parser and no abstract syntax tree:
evaluation *is* the parser.

It uses **Polish (prefix) notation** — an operator comes before its operands:

```
add 1 2                       # → 3
if equal 1 1 "yes" "no"       # → "yes"
```

The original was a single ~700-line Lua file; this port is a single ~700-line
Nim file (`src/pangea.nim`) with no dependencies beyond the standard library.

## 2. Building and running

```sh
nimble build                      # compiles src/pangea.nim into ./pangea
nimble run pangea                 # build (if needed) and run
```

To build with optional SDL3 support (see [§21](#21-optional-sdl3-binding)):

```sh
nimble sdl                        # compiles src/pangea.nim into ./pangea_sdl
```

Run programs in three ways:

```sh
./pangea tests/en/factorial.words               # run a file (English)
echo 'print add 5 6' | ./pangea -               # run from stdin
./pangea                                        # interactive REPL
./pangea tests/it/fattoriale.parole             # Italian (extension selects it)
./pangea tests/zh/hello.words                   # Chinese
```

Convenience wrappers exist under `bin/bash/`:

```sh
bash bin/bash/test-nim-english.bash   # run all English tests
bash bin/bash/test-nim-italian.bash   # run all Italian tests
bash bin/bash/test-nim-zh.bash        # run all Chinese tests
```

## 3. The one idea: words with arity

Every token in a program is a *word*. The interpreter holds a table
(`wordDefinitions`) mapping a word's name to a pair `(arity, fn)`:

* `arity` — how many following *phrases* the word consumes as arguments;
* `fn` — a function that receives those argument phrases and returns a value.

For example `add` has arity 2, so `add 1 2` evaluates to `3`; `print` has
arity 1, so `print "hi"` prints and returns `"hi"`.

This table is the entire grammar. Adding a language feature is adding an entry
to `wordDefinitions` — nothing else in the interpreter changes.

## 4. How evaluation works

Two mutually recursive functions do all the work (in `src/pangea.nim`):

* `phraseLength(wordIndex)` — how many words the phrase starting at
  `wordIndex` spans. It lets a caller find where each argument ends.

* `evaluateWord(wordIndex)` — what the phrase starting at `wordIndex`
  evaluates to. It reads one word, decides its kind (literal / number /
  `do`-block / defined word / unknown word), gathers its `arity` argument
  phrases via `phraseLength`, and calls the word's `fn`.

They are recursive, but neither hard-codes the language's grammar. `do ... end`
blocks are handled by the fact that a nested `do` phrase consumes its own
`end` through the recursive call — so blocks nest for free.

A program is run by wrapping it in an implicit `do ... end` and evaluating
that one block (see `executeProgram`).

## 5. Values and truthiness

Pangea has six value kinds, mapped to a single tagged union in Nim:

| Kind    | Nim field    | Example literal          |
|---------|--------------|--------------------------|
| nil     | —            | `nil`                    |
| boolean | `b`          | `true`, `false`          |
| number  | `n` (float)  | `42`, `-1`, `2.5`        |
| string  | `s`          | `"hello"`                |
| table   | `t`          | via `namespace`          |
| list    | `l` (seq)    | `list`, `push list 1`    |

**Truthiness** follows Lua: only `nil` and `false` are falsy; everything else
(including `0`, `""`, and empty tables) is truthy. `if`, `while`, `not` and
`conditional` all use this rule.

Numbers are a single float type (like Lua); the printer drops a trailing `.0`
on whole numbers, so `print add 5 6` shows `11` and `print divide 10 4` shows
`2.5`.

## 6. The complete word reference

`EN` is the canonical (English) name, `IT` the Italian surface, `ZH` the
Chinese surface; `?`, `!` and `namespace` are the same in every language. `A`
is arity. Words marked ⭐ are additions made by this Nim port.

### Output and input

| EN | IT | A | Description |
|----|----|---|-------------|
| `print` | `stampa` | 1 | Render and print a value; returns the value. |
| `read_text` | `leggi_testo` | 0 | Read one line from stdin (empty string at EOF). |
| `to_number` | `numero_da_testo` | 1 | Parse a string to a number; `nil` if not a number. |

### Arithmetic and strings

| EN | IT | A | Description |
|----|----|---|-------------|
| `add` | `somma` | 2 | `a + b` |
| `multiply` | `moltiplica` | 2 | `a * b` |
| `modulus` | `modulo` | 2 | `a mod b` |
| `subtract` ⭐ | `sottrai` | 2 | `a - b` |
| `divide` ⭐ | `dividi` | 2 | `a / b` (error on division by zero) |
| `concat` ⭐ | `concatena` | 2 | Concatenate the rendered forms of two values |

### Constants and logic

| EN | IT | A | Description |
|----|----|---|-------------|
| `true` | `vero` | 0 | The boolean `true` |
| `false` | `falso` | 0 | The boolean `false` |
| `nil` | `nullo` | 0 | The nil value |
| `not` | `non` | 1 | Logical negation (Lua truthiness) |
| `equal` | `uguale` | 2 | Equality across value kinds |

### Comparison

| EN | IT | A | Description |
|----|----|---|-------------|
| `greater` | `maggiore` | 2 | `a > b` |
| `less` ⭐ | `minore` | 2 | `a < b` |
| `less_equal` ⭐ | `minore_uguale` | 2 | `a <= b` |
| `greater_equal` ⭐ | `maggiore_uguale` | 2 | `a >= b` |

### Control flow

| EN | IT | A | Description |
|----|----|---|-------------|
| `if` | `se` | 3 | `if <cond> <then> <else>` (lazy branches) |
| `conditional` | `condizionale` | 1 | Flat multi-way conditional: `conditional { c1 r1 ... else d }` |
| `else` | `altrimenti` | 0 | `true`; the default clause inside `conditional` |
| `while` | `mentre` | 2 | Loop while the condition is truthy |
| `repeat` | `ripeti` | 2 | Run a body `n` times |
| `return` | `ritorna` | 1 | Return a value from a word (or stop the program) |
| `break` | `interrompi` | 1 | Exit a loop, yielding a value |
| `continue` | `continua` | 0 | Skip to the next loop iteration |
| `dont` | `non_fare` | 1 | Take one argument but evaluate nothing |
| `pass` | `passa` | 0 | An explicit no-op |

### Variables

| EN | IT | A | Description |
|----|----|---|-------------|
| `set` | `metti` | 2 | `set "name" <value>` |
| `get` | `prendi` | 1 | `get "name"` (nil if unset) |
| `increment` | `incrementa` | 1 | `increment "name"` → `vars[name] + 1` |
| `variable_get` | `prendi_variabile` | 2 | Read from an explicit namespace |
| `variable_set` | `metti_variabile` | 3 | Write into an explicit namespace |
| `namespace` | — | 0 | Return the current frame's variables table |

### Lists

A `list` is an ordered sequence of values — the "array" half of Lua's tables,
which the original Nim port had dropped. Indexes are **0-based**. `equal`
compares lists element-wise, so `equal list list` is `true`.

| EN | IT | A | Description |
|----|----|---|-------------|
| `list` ⭐ | `lista` | 0 | New empty list |
| `push` ⭐ | `inserisci` | 2 | Append a value; returns the list |
| `pop` ⭐ | `estrai` | 1 | Remove & return the last element (nil if empty) |
| `len` ⭐ | `lunghezza` | 1 | Number of elements |
| `get_at` ⭐ | `prendi_indice` | 2 | Element at 0-based index (nil if out of range) |
| `set_at` ⭐ | `metti_indice` | 3 | Write element at 0-based index |
| `insert` ⭐ | `inserisci_indice` | 3 | Insert at 0-based index |
| `random` ⭐ | `casuale` | 1 | Random integer in `[0, n)` |

### SDL (optional — only when built with `-d:sdl`)

These words are registered only when the interpreter is built with
`nimble sdl` (see [§21](#21-optional-sdl3-binding)). Handles are ordinary
integers. Like the rest of the language, SDL words are localized through the
locale dictionaries, so they have Italian/Chinese names too (`sdl_init` →
`sdl_avvia` / `初始化`, `sdl_create_window` → `sdl_crea_finestra` / `创建窗口`,
etc.).

| EN | A | Description |
|----|---|-------------|
| `sdl_init` | 0 | Initialise SDL video (returns a boolean) |
| `sdl_create_window` | 3 | `sdl_create_window "title" w h` → window handle |
| `sdl_create_renderer` | 1 | → renderer handle |
| `sdl_set_draw_color` | 5 | Set the draw colour `r g b a` |
| `sdl_render_clear` | 1 | Clear the renderer |
| `sdl_fill_rect` | 5 | Fill a rectangle `x y w h` |
| `sdl_present` | 1 | Present the frame |
| `sdl_set_window_title` | 2 | Set the window title |
| `sdl_ticks` | 0 | Milliseconds since SDL init |
| `sdl_poll_event` | 0 | Event type (number) or `nil` if none |
| `sdl_event_key` | 0 | Keycode of the last polled event |
| `sdl_destroy_renderer` / `sdl_destroy_window` / `sdl_quit` | 1/1/0 | Cleanup |
| `sdl_error` | 0 | Last SDL error string |
| `sdl_event_*`, `sdl_key_*` | 0 | Event-type / keycode constants |

### Functions and files

| EN | IT | A | Description |
|----|----|---|-------------|
| `define_word` | `definisci_parola` | 3 | Define a new word: `define_word "name" <arity> <body>` |
| `argument` | `argomento` | 1 | Read the n-th (1-based) argument |
| `!` | — | 1 | Include and run a file: `! "file.words"` |
| `?` | — | 0 | List all defined words and their arities |

`do ... end` (`fai ... fine`) is not a word in the table; it is special-cased
in the evaluator as a block. `exit` (`esci`) is recognised only by the REPL.

## 7. Syntax sugar

The tokenizer rewrites four shorthand forms into ordinary words:

| Sugar | Expands to | Notes |
|-------|-----------|-------|
| `$name` | `get "name"` | read a variable |
| `name=` | `set "name"` | write a variable (value follows) |
| `@n` | `argument n` | read the n-th argument |
| `{` … `}` | `do` … `end` | block shorthand |

So these two programs are equivalent:

```
i= 1
while not greater $i 10 { print $i  i= add $i 1 }
```

```
set "i" 1
while not greater get "i" 10 do print get "i" set "i" add get "i" 1 end
```

## 8. String literals and escapes

Quoted strings are the only literal form. Supported escapes:

| Escape | Result |
|--------|--------|
| `\"` | `"` |
| `\\` | `\` |
| `\n` | newline |
| `\t` | tab |

An invalid escape or an unterminated string/escape raises an error.

```
print "line1\nline2"      # prints two lines
print "quote: \"ok\""     # prints  quote: "ok"
```

## 9. Comments

`#` starts a line comment, which runs to the end of the line:

```
print add 1 2   # this is a comment
```

This also makes a `#!/usr/bin/env pangea` shebang line harmless, so programs
can be made executable directly.
## 10. Variables and scoping

Variables live in the **call stack** — a stack of frames. The base frame holds
global variables; each user-defined word call pushes a fresh frame (with its
arguments and empty locals) and pops it on return. This gives words lexical
scoping:

```
set "x" 10
define_word "f" 0 { x= 20  print $x }   # x= 20 writes into f's own frame
f                                       # → 20
print $x                                # → 10 (global x unchanged)
```

`set`/`get`/`increment` read and write the **top** frame's locals. `argument n`
reads the n-th argument of the top frame. `namespace` returns the top frame's
variables table, which `variable_get`/`variable_set` can then mutate — a
deliberate escape hatch for advanced use.

## 11. Control flow

`if` takes three phrases and evaluates **only** the branch taken (the other
branch is never touched, because its argument is passed as a word index, not
eagerly evaluated).

```
if equal 0 modulus $n 2 "even" "odd"
```

`while` re-tests its condition each iteration; `repeat n` runs its body `n`
times. `conditional` is a flat if/else-if chain that avoids deep nesting:

```
define_word "grade" 1 {
    conditional {
        not greater @1 59 "F"
        not greater @1 69 "D"
        not greater @1 79 "C"
        not greater @1 89 "B"
        else "A"
    }
}
print grade 72     # → "C"
```

`return`, `break` and `continue` are implemented as exceptions raised from the
body and caught by the nearest enclosing loop/word/program, so they unwind
cleanly through any number of nested calls.

## 12. Defining words (functions)

`define_word "name" <arity> <body>` adds a word to the table. The body is a
phrase (usually a `do ... end` block) stored by index and evaluated on each
call with a fresh frame. Recursion works because the word is registered before
its body ever runs:

```
define_word "factorial" 1
  if equal 0 argument 1
    1
    multiply argument 1 factorial add -1 argument 1

print factorial 5     # → 120
```

## 13. File includes

`! "file.words"` loads and runs another file. Relative paths resolve against
the *including* file's directory (via a directory stack), so nested includes
work regardless of the process working directory:

```
! "lib/factorial.words"
print factorial 5
```

## 14. The REPL

With no file argument (or with `-`), the interpreter reads lines from stdin
and runs each one until EOF or the `exit` (`esci`) word:

```
$ ./pangea
pang version: 028
? for help
print add 5 6
11
exit
bye
```

`command_prompt` (`richiesta_comandi`) enters the REPL from inside a program.
`?` lists every defined word and its arity.

## 15. Errors and messages

Undefined words print a warning (with the source line) and continue with nil,
faithful to the original's forgiving style:

```
word: nosuchword definition not found (line 3)
```

Hard errors raise a clean message (with a stack trace showing the word at
fault), e.g.:

* `division by zero`
* `break outside loop` / `continue outside loop`
* `add expects numbers, got: abc`
* `cannot open words file: ...`
* `invalid escape sequence: \q`
* `unterminated string literal`

## 16. Locales

English is the canonical identity of every word. A program selects its language
in its own file — a `# lang: <code>` header, a `pangea-<code>` shebang, or the
`.parole` extension — and pulls in the canonical<->surface mappings with a
mapping-include:

```
# lang: it
! "it.dictionary"

stampa " Ciao "                  # print
metti "x" 10                     # set
se uguale 1 1 "si" "no"          # if
```

A `.parole` file selects Italian automatically (the extension is detected), so
`./pangea tests/it/fattoriale.parole` needs no flag. Includes inherit the
including file's locale unless they declare their own. `?`, `!` and `namespace`
are identical in every language. Adding a language means adding a
`.dictionary` file and including it.

## 17. The Nim port: adaptations from Lua

The port is deliberately faithful, but makes these improvements:

* **Typed `Value`** — a `ref object` case/tagged union replaces Lua's dynamic
  values, so the code is type-safe while still acting like one dynamic type.
* **Exception-based control flow** — `return`/`break`/`continue` use a single
  `PangSignal` exception instead of Lua's `error(signal(...))` + `pcall`
  unpacking.
* **Split call frames** — arguments (`args`) and locals (`vars`) are separated,
  removing the original's dual-purpose table (which the original's own comments
  flag as a "security issue").
* **`TableRef` for namespaces** — mirrors Lua's reference-table semantics.
* **1-based → 0-based** — `argument n` reads `frame.args[n-1]`.
* **Whole-token number parsing** — `parseNum` mirrors Lua's strict `tonumber`
  (rejecting `"42abc"`), since Nim's `parseFloat` has a different signature.
* **`template` tokenizer helpers** — mirror the Lua upvalue sharing and avoid a
  Nim closure capture of mutable string buffers.
* **Hashbang** — handled by the `#` comment rule, so the original's separate
  `hashbang_remove` is not needed.

## 18. Words added by the port

`subtract`, `divide`, `concat`, `less`, `less_equal`, `greater_equal` (and
their surface spellings) fill out the arithmetic/comparison set. Each is one entry
in `wordDefinitions` and one line in the translation table — a demonstration of
how extensible the word model is.

## 19. Testing

All canonical tests under `tests/` (`en/` English, `it/` Italian, `zh/` Chinese)
produce **byte-for-byte identical** output to the Lua reference. Run them with:

```sh
bash bin/bash/test-nim-english.bash
bash bin/bash/test-nim-italian.bash
bash bin/bash/test-nim-zh.bash
```

## 20. License

MIT — see [LICENSE](LICENSE). Original Lua implementation © 2021 Dario
Cangialosi.

## 21. Optional SDL3 binding

When built with `nimble sdl` (equivalently `nim c -d:sdl src/pangea.nim`), the
interpreter additionally links SDL3 and registers the SDL words listed above, so
`.words` programs can open a window, draw rectangles, and read keyboard events.
The default `nimble build` stays stdlib-only — the entire binding lives behind
`when defined(sdl)` in `src/pangea.nim`.

SDL handles (window / renderer) are exposed as ordinary integers. Combined with
the `list` type (for grid positions), this is enough to write real games in
Pangea itself — see [`programs/`](programs/) for `grid.words`, `snake.words`
and `tetris.words`, ported from
[arkenidar/nim_sdl](https://github.com/arkenidar/nim_sdl).

SDL words are localized through the locale dictionaries, so they have Italian
and Chinese names too. The programs ship per-language versions —
`programs/en/`, `programs/it/`, `programs/zh/` — run with
`./pangea_sdl programs/it/serpente.parole` (the `.parole` extension selects
Italian automatically) or `./pangea_sdl programs/zh/grid.words` (a `# lang: zh`
header + `! "zh.dictionary"`).

```sh
nimble sdl
./pangea_sdl programs/en/snake.words
```

Headless smoke test (no display needed; the dummy driver auto-quits):

```sh
SDL_VIDEODRIVER=dummy timeout 3 ./pangea_sdl programs/en/grid.words
```

A self-contained Windows `.exe` can also be cross-compiled from Linux (see
[`programs/README.md`](programs/README.md) — `make sdl3-win` then `make
sdl-win`) and used by drag-and-drop; `.parole` files switch to Italian
automatically. Termux (Android) builds natively with `make termux`.
