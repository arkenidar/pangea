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

## Traits conserved from the original

- A **single self-explicative file** (`src/pangea.nim`, stdlib only).
- The **`phraseLength` + `evaluateWord`** recursive evaluator — no parser and
  no AST; adding a feature means adding a `wordDefinitions` entry.
- **Bilingual** (English / Italian) via a table-driven `tr()`.
- Polish notation, `$name` / `name=` / `@i` / `{ }` sugar, quoted strings with
  escapes, `#` comments, file includes (`!`), and a REPL.

## Additions over the original

- New words: `subtract`, `divide`, `concat`, `less`, `less_equal`, `greater_equal`.
- Nicer error messages (with source line numbers), a typed `Value`, and
  exception-based control flow.

## Docs

- **[MANUAL.md](MANUAL.md)** — the full manual.
- `docs/` — the original HTML documentation.
- `tests/` — runnable examples (`.words` English, `.parole` Italian).

## Test

```sh
bash bin/bash/test-nim-english.bash
bash bin/bash/test-nim-italian.bash
```

All 16 canonical tests produce byte-for-byte identical output to the Lua
reference.

## License

MIT — see [LICENSE](LICENSE).
