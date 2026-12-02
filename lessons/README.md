# Learning Pangea / Pang — progressively, with guided examples

Self-contained, heavily-commented example programs for learning the
[Pangea/Pang](https://github.com/arkenidar/pangea) language (Polish-notation),
grouped by stage. This mirrors the stage-by-stage structure of
[nim-learning-nim-language-system](https://github.com/arkenidar/nim-learning-nim-language-system).

Each file runs on its own. Run examples **from the repo root** (after
`nimble build`):

```sh
./pangea lessons/stage1/hello.words
./pangea italian lessons/stage7/italiano.parole   # Italian mode
```

Run every lesson (and every test) with one command:

```sh
bash bin/bash/run-lessons.bash   # or: make lessons
make test                        # all English + Italian tests
```

## Layout

```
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

See [`MANUAL.md`](../MANUAL.md) for the complete language reference and the
interpreter's internals.

## Table of contents

1. [First contact](#1-first-contact-stage1) — `print`, comments, literals, truthiness
2. [Polish notation & arithmetic](#2-polish-notation--arithmetic-stage2) — prefix words, nesting
3. [Variables & scoping](#3-variables--scoping-stage3) — `set`/`get`, sugar, frames
4. [Control flow](#4-control-flow-stage4) — `if`/`conditional`, loops, `break`/`continue`/`return`
5. [Defining words](#5-defining-words-stage5) — `define_word`, `@n`, recursion
6. [Strings & input](#6-strings--input-stage6) — escapes, `concat`, `to_number`, `read_text`
7. [Bilingual mode](#7-bilingual-mode-stage7) — Italian keywords
8. [Files & REPL](#8-files--repl-stage8) — `!` includes, `?` help
9. [Full programs](#9-full-programs-stage9) — FizzBuzz, primality

---

## 1. First contact (`stage1/`)

### Running a program
- `./pangea file.words` — run a program file.
- `./pangea -` — read a program from stdin.
- `./pangea` — start the interactive REPL.
- `#!/usr/bin/env pangea` on line 1 is harmless: `#` starts a line comment.

### Literals and values
Pangea has five value kinds: nil, boolean, number, string, table. Numbers are
a single float type; strings are the only quoted literal form.

```pangea
print true            # boolean (arity 0 word)
print nil             # the nil value
print "a string"      # string literal
print 42              # number (renders as "42", not "42.0")
```

### Truthiness (Lua rules)
Only `nil` and `false` are falsy; **everything else** (including `0` and `""`)
is truthy. `not` negates using this rule.

```pangea
print not 0           # false  (0 is truthy)
```

## 2. Polish notation & arithmetic (`stage2/`)

The operator comes **before** its operands. Every word knows its **arity**
(how many following phrases it consumes), which is what makes expressions nest
without parentheses.

```pangea
print add 1 2          # 3
print divide 10 4      # 2.5
print add multiply 2 3 4      # (2 * 3) + 4  -> 10
print multiply add 2 3 4      # (2 + 3) * 4  -> 20
```

Words: `add`, `subtract`, `multiply`, `divide`, `modulus`. `subtract`,
`divide`, `less`, `less_equal`, `greater_equal` are additions made by the Nim
port; `add`, `multiply`, `modulus`, `greater` are the originals.

## 3. Variables & scoping (`stage3/`)

```pangea
set "x" 10           # write
get "x"              # read
increment "x"        # x = x + 1, returns the new value
```

Sugar rewrites into ordinary words:

| Sugar     | Expands to          |
|-----------|---------------------|
| `$name`   | `get "name"`        |
| `name=`   | `set "name" <value>`|
| `@n`      | `argument n`        |
| `{ ... }` | `do ... end`        |

Variables live in a call stack of frames; each word call pushes a fresh frame,
so a word's `name=` writes stay local.

## 4. Control flow (`stage4/`)

```pangea
if equal 1 1 "yes" "no"        # if <cond> <then> <else> (lazy)
while not greater $i 5 { ... } # while <cond> <body>
repeat 3 { ... }               # run body n times
```

`conditional` is a flat multi-way conditional:

```pangea
conditional { test1 result1  test2 result2  else default }
```

`break <v>` exits a loop; `continue` skips an iteration; `return <v>` exits a
word. They unwind via an internal signal, so they cross any nesting depth.

## 5. Defining words (`stage5/`)

```pangea
define_word "square" 1 { return multiply @1 @1 }
```

`define_word "name" <arity> <body>` adds a word. The body runs in a fresh
frame with its arguments bound to `@1`, `@2`, … (`argument n`). A word returns
the value of its last phrase, or an explicit `return <v>`. A word may call
itself because it is registered before its body runs (recursion).

## 6. Strings & input (`stage6/`)

Escapes: `\"` `\\` `\n` `\t`. `concat` joins the rendered forms of two values.
`to_number` parses a string (nil if invalid); `read_text` reads one line from
stdin.

```pangea
print concat "n=" 42       # n=42
print to_number "42"       # 42
set "raw" read_text        # read one line from stdin
```

## 7. Bilingual mode (`stage7/`)

Passing `italian` as the first argument switches every keyword to Italian via a
single translation table (`tr()`). Sugar is language-independent.

```sh
./pangea italian lessons/stage7/italiano.parole
```

| EN             | IT                 |
|----------------|--------------------|
| `print`        | `stampa`           |
| `define_word`  | `definisci_parola` |
| `if` / `else`  | `se` / `altrimenti`|
| `add`          | `somma`            |
| `equal`        | `uguale`           |
| `true`/`false` | `vero`/`falso`     |

## 8. Files & REPL (`stage8/`)

`! "file.words"` includes and runs another file; relative paths resolve against
the including file's directory. `?` lists every defined word and its arity.

```pangea
! "lib/square.words"   # load reusable words
print square 7         # 49
```

## 9. Full programs (`stage9/`)

`fizzbuzz.words` and `prime.words` combine helper words, variables, loops, and
conditionals into complete programs.

## Official resources
- Pangea/Pang repository: https://github.com/arkenidar/pangea
- Full manual: [`MANUAL.md`](../MANUAL.md)
- HTML docs: [`docs/`](../docs/)
