# Release Notes: Windows console UTF-8 (Chinese) output

## Summary

The Windows `.exe` now renders UTF-8 text — including the Chinese locale —
correctly in a console window, and under Wine, instead of showing mojibake
like `������`.

## Root cause

Pangea always emitted correct UTF-8 bytes (verified by hex-dumping piped
output). The garbling appeared only when stdout was an *attached console*: the
Windows/Wine console re-encodes a program's **byte** output through a legacy
single-byte ANSI/OEM codepage (CP1252 on typical Wine setups), which mangles
each multi-byte UTF-8 sequence into `�` (U+FFFD).

Notably, `SetConsoleOutputCP(CP_UTF8)` alone does **not** fix this under Wine:
Wine reports the codepage change as successful but keeps converting byte output
through the ANSI codepage.

## Fix

- When stdout is an attached console on Windows, output now goes through
  `WriteConsoleW` — the console's native **UTF-16** API — so text reaches the
  console as Unicode instead of codepage-interpreted bytes. This renders
  correctly on real Windows *and* under Wine.
- `SetConsoleOutputCP` / `SetConsoleCP(CP_UTF8)` are also set at startup, for
  any remaining byte output and for console *input* (the REPL) on real Windows.
- When stdout is redirected (a pipe or file) there is no console, so
  `WriteConsoleW` is skipped and raw UTF-8 bytes flow through unchanged —
  piped output is byte-for-byte identical to before.

## Behaviour

No language or runtime behaviour changes; this only changes *how* output is
written to a Windows console. The Linux build is untouched, and all
English / Italian / Chinese test suites still pass byte-for-byte (`make test`).

## Rebuilding the Windows console binary

```sh
nim c -d:release --os:windows --cpu:amd64 --app:console \
  --gcc.exe:x86_64-w64-mingw32-gcc --gcc.linkerexe:x86_64-w64-mingw32-gcc \
  -o:pangea.exe src/pangea.nim
```

## Verification

- `wine pangea.exe examples/nihao.words` now prints the Chinese example
  correctly in a console (`pang 版本: 028`, `你好，世界！`, …).
- `make test` (Linux, all locales) passes against the reference with no diffs.
