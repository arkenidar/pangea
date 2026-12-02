# =============================================================================
# pang: polish notation language -- Nim port
# pang: linguaggio a notazione polacca -- port in Nim
#
# A faithful, self-explicative port of arkenidar/pangea (originally Lua)
# to Nim, conserving the original's "words with arity" model, the
# recursive phraseLength/evaluateWord evaluator, the bilingual
# (English/Italian) table-driven translation, the syntax sugar, the file
# includes, and the REPL -- while adding a few tasteful words
# (subtract / divide / concat / less / less_equal / greater_equal) and
# clearer error messages through a typed Value and Nim exceptions.
#
# Build:   nimble build              (produces the ./pangea binary)
# Run:     ./pangea [italian] <file>  -- execute a .words/.parole file
#          ./pangea -                 -- read programs from stdin (REPL)
# Docs:    README.md (short)          MANUAL.md (full manual)
#
# The whole language is a single idea, stated twice:
#   * phraseLength(word_index) -- how many words a phrase spans;
#   * evaluateWord(word_index) -- what a phrase evaluates to.
# Every construct (literals, operators, control flow, functions) is just a
# "word" with an arity kept in the wordDefinitions table, so the evaluator
# never hard-codes any grammar: adding a feature means adding a table entry.
# =============================================================================

import std/[os, tables, strutils, math, random, unicode]

# ---- optional SDL3 binding (compiled only with `-d:sdl`) --------------------
# Built with `nim c -d:sdl src/pangea.nim`, SDL3 is linked and a set of
# graphics/input "words" becomes available so `.words` programs can open a
# window and draw (see games/*.words, ported from arkenidar/nim_sdl). Without
# `-d:sdl` this whole block vanishes and the build stays stdlib-only.
when defined(sdl):
  const
    SDL_INIT_VIDEO              = 0x00000020'u32
    SDL_EVENT_QUIT              = 0x00000100'u32
    SDL_EVENT_WINDOW_CLOSE_REQUESTED = 0x00000210'u32
    SDL_EVENT_KEY_DOWN          = 0x00000300'u32

    SDLK_ESCAPE                 = 0x0000001b'u32
    SDLK_RETURN                 = 0x0000000d'u32
    SDLK_SPACE                  = 0x00000020'u32
    SDLK_R                      = 0x00000072'u32
    SDLK_X                      = 0x00000078'u32
    SDLK_Z                      = 0x0000007a'u32
    SDLK_LEFT                   = 0x40000050'u32
    SDLK_RIGHT                  = 0x4000004f'u32
    SDLK_DOWN                   = 0x40000051'u32
    SDLK_UP                     = 0x40000052'u32

  type
    SDL_Window   = object
    SDL_Renderer = object

    SDL_FRect {.bycopy.} = object
      x, y, w, h: cfloat

    SDL_KeyboardEvent {.bycopy.} = object
      typeVal:   uint32
      reserved:  uint32
      timestamp: uint64
      windowID:  uint32
      which:     uint32
      scancode:  int32
      key:       uint32   # SDL_Keycode
      modVal:    uint16   # SDL_Keymod
      raw:       uint16
      down:      bool
      repeat:    bool

    # SDL_Event is a C union: first member is the type, padded to 128 bytes.
    SDL_Event {.union, bycopy.} = object
      typeVal: uint32
      key:     SDL_KeyboardEvent
      padding: array[128, uint8]

  proc SDL_Init(flags: uint32): bool {.importc, cdecl.}
  proc SDL_CreateWindow(title: cstring, w, h: cint, flags: uint64): ptr SDL_Window {.importc, cdecl.}
  proc SDL_CreateRenderer(window: ptr SDL_Window, name: cstring): ptr SDL_Renderer {.importc, cdecl.}
  proc SDL_SetRenderDrawColor(renderer: ptr SDL_Renderer, r, g, b, a: uint8): bool {.importc, cdecl.}
  proc SDL_RenderClear(renderer: ptr SDL_Renderer): bool {.importc, cdecl.}
  proc SDL_RenderFillRect(renderer: ptr SDL_Renderer, rect: ptr SDL_FRect): bool {.importc, cdecl.}
  proc SDL_RenderPresent(renderer: ptr SDL_Renderer): bool {.importc, cdecl.}
  proc SDL_PollEvent(event: ptr SDL_Event): bool {.importc, cdecl.}
  proc SDL_SetWindowTitle(window: ptr SDL_Window, title: cstring): bool {.importc, cdecl.}
  proc SDL_GetTicks(): uint64 {.importc, cdecl.}
  proc SDL_DestroyRenderer(renderer: ptr SDL_Renderer) {.importc, cdecl.}
  proc SDL_DestroyWindow(window: ptr SDL_Window) {.importc, cdecl.}
  proc SDL_Quit() {.importc, cdecl.}
  proc SDL_GetError(): cstring {.importc, cdecl.}

  when defined(windows):
    {.passL: "-Wl,-Bstatic -lSDL3 -Wl,-Bdynamic -lkernel32 -luser32 -lgdi32 -lwinmm -limm32 -lole32 -loleaut32 -lversion -luuid -ladvapi32 -lsetupapi -lshell32 -ldinput8".}
  elif defined(linux):
    when defined(sdlDyn):
      # Dynamic link against SDL3 wherever it is installed (e.g. Termux's
      # prefix); used by the Termux build.
      {.passL: "-lSDL3 -pthread -lm".}
    else:
      # Static, self-contained Linux binary (SDL3 in /usr/local).
      {.passL: "-L/usr/local/lib -Wl,-Bstatic -lSDL3 -Wl,-Bdynamic -pthread -lm".}
  else:
    # Other Unix-like platforms (macOS, Android/Termux, ...): dynamic link.
    {.passL: "-lSDL3".}

const pangVersion = "028"

type
  # The kinds a Pangea value can take. The Lua original used Lua's dynamic
  # values (nil / boolean / number / string / table); here each one maps to a
  # single tagged union, so the rest of the code stays type-safe while still
  # behaving like one dynamic value type.
  ValueKind = enum vkNil, vkBool, vkNum, vkStr, vkTable, vkList

  # The one dynamic value: every Pangea value is one of these. The `case`
  # field is the tag; only the matching branch's field is valid at a time.
  # `t` is a TableRef (heap-allocated) so `namespace` can hand out a *shared*
  # reference to the current variables table without copy-on-write surprises.
  Value = ref object
    case kind: ValueKind
    of vkNil: discard
    of vkBool: b: bool
    of vkNum: n: float      # numbers are a single float type, like Lua
    of vkStr: s: string
    of vkTable: t: TableRef[string, Value]
    of vkList: l: seq[Value]    # ordered list (the array half of Lua tables)

  # A "word" is the only unit of the language: it knows its arity (how many
  # argument *phrases* it consumes) and a function that evaluates them.
  # `fn` receives the *word indices* of its arguments (not their values), so
  # each built-in decides which arguments to actually evaluate -- this is
  # precisely what makes `if`, `while`, `dont`, `conditional` etc. lazy.
  Word = object
    arity: int
    fn: proc(args: seq[int]): Value {.closure.}

  # Control-flow signals for return/break/continue. These are raised from deep
  # inside the evaluator and caught by the nearest enclosing loop / function /
  # program boundary -- the Nim analogue of the original Lua
  # `error(signal(...))` + `pcall` non-local jumps (cleaner: no result/status
  # unpacking at each call site).
  SignalKind = enum skReturn, skBreak, skContinue
  PangSignal = object of CatchableError
    kind: SignalKind
    value: Value

  # User-facing errors (bad operand, division by zero, file not found, ...).
  # In Nim 2.x exceptions are value objects; `newException` wraps them in a
  # `ref` when they are raised.
  PangError = object of CatchableError

  # A call frame. The Lua original stored arguments and variables in one dual
  # table; we split them for clarity (and to remove the aliasing the original
  # itself flagged as a "security issue"): `args` backs `argument`, `vars`
  # backs `get`/`set`/`increment`. Each user-defined word call pushes a fresh
  # frame, which is what gives words lexical scoping.
  Frame = object
    args: seq[Value]
    vars: TableRef[string, Value]

# The interpreter is a small set of global tables, mirroring the original's
# file-scoped Lua locals. `words`, `stringLiterals` and `wordLines` are three
# parallel sequences indexed by the same word position.
var
  language = ""              # "" = English, "italian" = Italian
  words: seq[string] = @[]   # the tokenized program, appended per program
  stringLiterals: seq[bool] = @[] # true at i => words[i] is a string literal
  wordLines: seq[int] = @[]  # source line of each token (nicer error messages)
  wordDefinitions = initTable[string, Word]() # name -> {arity, fn}
  callStack = @[Frame(args: @[], vars: newTable[string, Value]())] # scoping
  fileDirStack: seq[string] = @[] # stack of dirs for relative file includes

# The bilingual layer: English is canonical, and `tr()` maps every word to its
# Italian twin at runtime when `language == "italian"`. Words such as `?`, `!`
# and `namespace` are intentionally absent (used identically in both
# languages). The new Nim-port words are listed at the bottom.
var translateItalian = {
  "pang version: ": "pang versione: ",
  "exit": "esci",
  "print": "stampa",
  "define_word": "definisci_parola",
  "multiply": "moltiplica",
  "argument": "argomento",
  "do": "fai",
  "end": "fine",
  "set": "metti",
  "get": "prendi",
  "variable_set": "metti_variabile",
  "variable_get": "prendi_variabile",
  "caller_set": "metti_chiamante",
  "caller_get": "prendi_chiamante",
  "while": "mentre",
  "not": "non",
  "greater": "maggiore",
  "if": "se",
  "equal": "uguale",
  "modulus": "modulo",
  "string": "stringa",
  "add": "somma",
  "true": "vero",
  "false": "falso",
  "dont": "non_fare",
  "pass": "passa",
  "nil": "nullo",
  "return": "ritorna",
  "break": "interrompi",
  "continue": "continua",
  "else": "altrimenti",
  "conditional": "condizionale",
  "word:": "parola:",
  " definition not found": " definizione non trovata",
  "command_prompt": "richiesta_comandi",
  "read_text": "leggi_testo",
  "to_number": "numero_da_testo",
  "repeat": "ripeti",
  "increment": "incrementa",
  # --- new words added by the Nim port ---
  "subtract": "sottrai",
  "divide": "dividi",
  "concat": "concatena",
  "less": "minore",
  "less_equal": "minore_uguale",
  "greater_equal": "maggiore_uguale",
  # --- list words (Nim port) ---
  "list": "lista",
  "push": "inserisci",
  "pop": "estrai",
  "len": "lunghezza",
  "get_at": "prendi_indice",
  "set_at": "metti_indice",
  "insert": "inserisci_indice",
  "random": "casuale",
  # --- SDL words (Nim port) ---
  "sdl_init": "sdl_avvia",
  "sdl_create_window": "sdl_crea_finestra",
  "sdl_create_renderer": "sdl_crea_renderer",
  "sdl_set_draw_color": "sdl_imposta_colore",
  "sdl_render_clear": "sdl_pulisci",
  "sdl_fill_rect": "sdl_riempi_rettangolo",
  "sdl_present": "sdl_presenta",
  "sdl_set_window_title": "sdl_imposta_titolo",
  "sdl_ticks": "sdl_millisecondi",
  "sdl_poll_event": "sdl_prossimo_evento",
  "sdl_event_key": "sdl_tasto_evento",
  "sdl_destroy_renderer": "sdl_distruggi_renderer",
  "sdl_destroy_window": "sdl_distruggi_finestra",
  "sdl_quit": "sdl_esci",
  "sdl_error": "sdl_errore",
  "sdl_init_video": "sdl_avvia_video",
  "sdl_event_quit": "sdl_evento_esci",
  "sdl_event_window_close": "sdl_evento_chiusura",
  "sdl_event_key_down": "sdl_evento_tasto_premuto",
  "sdl_key_escape": "sdl_tasto_esc",
  "sdl_key_return": "sdl_tasto_invio",
  "sdl_key_space": "sdl_tasto_spazio",
  "sdl_key_r": "sdl_tasto_r",
  "sdl_key_x": "sdl_tasto_x",
  "sdl_key_z": "sdl_tasto_z",
  "sdl_key_left": "sdl_tasto_sinistra",
  "sdl_key_right": "sdl_tasto_destra",
  "sdl_key_down": "sdl_tasto_giu",
  "sdl_key_up": "sdl_tasto_su",
}.toTable

proc tr(s: string): string =
  ## translate / traduci -- resolve an English word to its Italian form when
  ## running in Italian mode; otherwise return it unchanged. Used everywhere a
  ## keyword is produced or matched, so flipping one string retargets the
  ## entire language.
  if language == "italian":
    if translateItalian.hasKey(s):
      return translateItalian[s]
    # an unknown key is not fatal: warn once and fall back to the English word
    echo "can't translate: " & s
    return s
  return s

# ---- value constructors & helpers -----------------------------------------
# Small tagged-union constructors and utilities used across the built-ins.

proc nilV(): Value = Value(kind: vkNil)
proc boolV(b: bool): Value = Value(kind: vkBool, b: b)
proc numV(n: float): Value = Value(kind: vkNum, n: n)
proc strV(s: string): Value = Value(kind: vkStr, s: s)
proc tableV(t: TableRef[string, Value]): Value = Value(kind: vkTable, t: t)
proc listV(s: seq[Value]): Value = Value(kind: vkList, l: s)

proc truthy(v: Value): bool =
  ## Lua truthiness: only `nil` and `false` are falsy; everything else (0,
  ## "", empty tables) is truthy. Drives `if`, `while`, `not` and `conditional`.
  case v.kind
  of vkNil: false
  of vkBool: v.b
  else: true

proc numToStr(n: float): string =
  # Render numbers the way the bundled LuaJIT prints them: whole floats drop
  # the ".0" (so `print add 5 6` shows "11", not "11.0"); everything else
  # uses Nim's shortest representation (so `print divide 10 4` shows "2.5").
  if n == floor(n) and abs(n) <= 9_007_199_254_740_992.0:
    result = $n.int
  else:
    result = $n

proc render(v: Value): string =
  # Convert any value to its printed form (what `print` and `concat` show).
  case v.kind
  of vkNil: "nil"
  of vkBool: (if v.b: "true" else: "false")
  of vkNum: numToStr(v.n)
  of vkStr: v.s
  of vkTable:
    var parts: seq[string] = @[]
    for k, val in v.t[]:
      parts.add k & ": " & render(val)
    "{" & parts.join(", ") & "}"
  of vkList:
    var parts: seq[string] = @[]
    for val in v.l:
      parts.add render(val)
    "[" & parts.join(", ") & "]"

proc valuesEqual(a, b: Value): bool =
  # Structural equality for scalars; reference identity for tables (which is
  # exactly what Lua's `==` does on tables).
  if a.kind != b.kind:
    return false
  case a.kind
  of vkNil: true
  of vkBool: a.b == b.b
  of vkNum: a.n == b.n
  of vkStr: a.s == b.s
  of vkTable: a.t == b.t
  of vkList:
    if a.l.len != b.l.len:
      return false
    for i in 0 ..< a.l.len:
      if not valuesEqual(a.l[i], b.l[i]):
        return false
    true

proc parseNum(word: string, f: var float): bool =
  ## true if the whole word is a valid number (mirrors Lua `tonumber`, which
  ## rejects partial parses like "42abc"). `f` receives the parsed value.
  try:
    f = parseFloat(word)
    result = true
  except ValueError:
    result = false

proc phraseLength(wordIndex: int): int =
  ## How many words the phrase starting at `wordIndex` spans. This is half of
  ## the evaluator: it lets a caller find where each argument ends without a
  ## parser, by asking "how long is the phrase here?".
  ##
  ## Four cases:
  ##   * string literal or number ........ 1 word
  ##   * a `do ... end` block ............ 1 + all inner phrases + the `end`
  ##   * an unknown word ................. 1 word (tolerated; handled later)
  ##   * a known word .................... 1 + the lengths of its `arity` args
  let word = words[wordIndex]
  if stringLiterals[wordIndex]:
    return 1
  if word == tr("do"):
    # Scan forward, summing the length of each inner phrase, until the closing
    # `end` (or the buffer ends). This is nesting-aware *for free*: a nested
    # `do` phrase consumes its own `end` through the recursive call, so the
    # outer loop resumes right after it.
    var length = 1
    while true:
      if wordIndex + length >= words.len:
        return length + 1
      if words[wordIndex + length] == tr("end"):
        return length + 1
      length += phraseLength(wordIndex + length)
  var f: float
  if parseNum(word, f):
    return 1
  if not wordDefinitions.hasKey(word):
    return 1
  # A known word: 1 for itself plus the full span of each of its arguments.
  # e.g. `add 1 2` = 1 + 1("1") + 1("2") = 3 words.
  var length = 1
  for _ in 0 ..< wordDefinitions[word].arity:
    length += phraseLength(wordIndex + length)
  return length

proc evaluateWord(wordIndex: int): Value =
  ## Recursively evaluate the phrase starting at `wordIndex` -- the other half
  ## of the evaluator. It reads one word, decides what it is, and dispatches:
  ##
  ##   literal -> itself;  number -> its value;  `do` -> run the block;
  ##   known word -> collect `arity` argument phrases, then call its function;
  ##   unknown word -> print "definition not found" and yield nil.
  let word = words[wordIndex]
  if stringLiterals[wordIndex]:
    # A quoted literal evaluates to its own text (escapes already resolved).
    return strV(word)
  var f: float
  if parseNum(word, f):
    # A bare number token becomes a numeric value.
    return numV(f)
  if word == tr("do"):
    # A block: evaluate every phrase inside in order, returning the value of
    # the *last* one (mirroring the original's `do ... end` semantics).
    var idx = wordIndex + 1
    var evaluated = nilV()
    while idx < words.len and words[idx] != tr("end"):
      evaluated = evaluateWord(idx)
      idx += phraseLength(idx) # skip past the phrase we just evaluated
    return evaluated
  if not wordDefinitions.hasKey(word):
    # Naive-but-friendly: report and continue with nil (faithful to the
    # original), but now with the source line number.
    echo tr("word:") & word & tr(" definition not found") &
      " (line " & $wordLines[wordIndex] & ")"
    return nilV()
  let wd = wordDefinitions[word]
  # Collect the indices of each argument phrase. For `add 1 2` this yields
  # the indices of "1" and "2"; for `if` it yields three phrase starts.
  var args: seq[int] = @[]
  var argIdx = wordIndex + 1
  for _ in 0 ..< wd.arity:
    args.add argIdx
    argIdx += phraseLength(argIdx)
  # The word's function decides which of these to actually evaluate.
  return wd.fn(args)
# ---- built-in words --------------------------------------------------------
# Each of these is a `Word.fn`. Its `args` are word indices (not values), and
# it is responsible for deciding which of those to `evaluateWord`. That is why
# the whole language needs no AST: control flow is just a function that
# chooses to evaluate (or not evaluate) some of its argument phrases.

proc numAt(wordIndex: int, op: string): float =
  # Shared by every numeric word: evaluate one argument and insist it is a
  # number, raising a clear PangError otherwise (instead of leaking a Nim
  # FieldDefect from reading the wrong variant).
  let v = evaluateWord(wordIndex)
  if v.kind != vkNum:
    raise newException(PangError, op & " expects numbers, got: " & render(v))
  return v.n

proc printFunction(args: seq[int]): Value =
  # `print <value>` -- render and echo, returning the value itself (so `print`
  # can be used mid-expression).
  let v = evaluateWord(args[0])
  echo render(v)
  return v

proc readTextFunction(args: seq[int]): Value =
  # `read_text` -- read one line from stdin; empty string at EOF.
  var line: string
  if stdin.readLine(line): strV(line) else: strV("")

proc toNumberFunction(args: seq[int]): Value =
  # `to_number <value>` -- parse a string to a number (nil if not a number);
  # numbers pass through unchanged.
  let v = evaluateWord(args[0])
  case v.kind
  of vkNum: v
  of vkStr:
    var f: float
    if parseNum(v.s, f): numV(f) else: nilV()
  else: nilV()

# ---- arithmetic & string words ---------------------------------------------
# `subtract`/`divide`/`concat` (and the comparisons below) are Nim-port
# additions; the originals are `add`, `multiply`, `modulus`.

proc addFunction(args: seq[int]): Value =
  numV(numAt(args[0], "add") + numAt(args[1], "add"))

proc subtractFunction(args: seq[int]): Value =
  numV(numAt(args[0], "subtract") - numAt(args[1], "subtract"))

proc multiplyFunction(args: seq[int]): Value =
  numV(numAt(args[0], "multiply") * numAt(args[1], "multiply"))

proc divideFunction(args: seq[int]): Value =
  let d = numAt(args[1], "divide")
  if d == 0.0:
    # nicer error than letting IEEE inf/nan leak into a program
    raise newException(PangError, "division by zero")
  numV(numAt(args[0], "divide") / d)

proc modulusFunction(args: seq[int]): Value =
  # Nim's `mod` on floats follows floored semantics, like Lua's `%`.
  numV(numAt(args[0], "modulus") mod numAt(args[1], "modulus"))

proc concatFunction(args: seq[int]): Value =
  # `concat a b` -- concatenate the *rendered* forms (so `concat "a" 1` -> "a1").
  strV(render(evaluateWord(args[0])) & render(evaluateWord(args[1])))

proc trueFunction(args: seq[int]): Value = boolV(true)
proc falseFunction(args: seq[int]): Value = boolV(false)
proc nilFunction(args: seq[int]): Value = nilV()

proc ifFunction(args: seq[int]): Value =
  # `if <cond> <then> <else>` -- evaluate only the branch that is taken; the
  # untaken branch's phrases are never touched (laziness via `fn` indices).
  if truthy(evaluateWord(args[0])):
    evaluateWord(args[1])
  else:
    evaluateWord(args[2])

# `else` is just `true`; inside `conditional` it acts as a "default" test that
# is always taken, so its following phrase is the default result.
proc elseFunction(args: seq[int]): Value = boolV(true)

proc conditionalFunction(args: seq[int]): Value =
  # `conditional { c1 r1 c2 r2 ... else d }` -- a flat if/else-if chain. Its
  # single argument is the block; inside it, (test, result) pairs are walked
  # by phrase length until a test is truthy.
  var i = args[0] + 1                 # skip past the opening `do`
  while i < words.len and words[i] != tr("end"):
    let testLen = phraseLength(i)     # how long is the test phrase?
    let resultIndex = i + testLen     # where its result phrase starts
    if resultIndex >= words.len or words[resultIndex] == tr("end"):
      break
    if truthy(evaluateWord(i)):       # first truthy test wins
      return evaluateWord(resultIndex)
    i = resultIndex + phraseLength(resultIndex) # skip the (test, result) pair
  return nilV()

proc newSignal(kind: SignalKind, value: Value): ref PangSignal =
  # Build a control-flow signal to `raise` from inside a word body.
  new(result)
  result.kind = kind
  result.value = value
  result.msg = "control flow signal"

proc whileFunction(args: seq[int]): Value =
  # `while <cond> <body>` -- re-evaluate the condition each turn; the body
  # runs until the condition is falsy, or a `break` returns its value.
  while truthy(evaluateWord(args[0])):
    try:
      discard evaluateWord(args[1])
    except PangSignal as s:
      case s.kind
      of skBreak: return s.value      # `break <v>` ends the loop with v
      of skContinue: discard          # `continue` jumps to the next turn
      of skReturn: raise              # let `return` bubble up untouched

proc repeatFunction(args: seq[int]): Value =
  # `repeat <n> <body>` -- run the body `n` times (n is evaluated once).
  let total = evaluateWord(args[0])
  if total.kind != vkNum:
    raise newException(PangError, "repeat expects a number, got: " & render(total))
  var last = nilV()
  for _ in 1 .. total.n.int:
    try:
      last = evaluateWord(args[1])
    except PangSignal as s:
      case s.kind
      of skBreak: return s.value
      of skContinue: discard
      of skReturn: raise
  return last

proc returnFunction(args: seq[int]): Value =
  # `return <v>` -- raise a return signal; the enclosing user word (or the
  # top-level program) turns it into its result.
  raise newSignal(skReturn, evaluateWord(args[0]))

proc breakFunction(args: seq[int]): Value =
  raise newSignal(skBreak, evaluateWord(args[0]))

proc continueFunction(args: seq[int]): Value =
  raise newSignal(skContinue, nilV())

proc notFunction(args: seq[int]): Value =
  # `not <x>` -- logical negation using Lua truthiness (not a strict `!x`).
  boolV(not truthy(evaluateWord(args[0])))

proc equalFunction(args: seq[int]): Value =
  # `equal a b` -- works across value kinds (numbers, strings, booleans, nil).
  boolV(valuesEqual(evaluateWord(args[0]), evaluateWord(args[1])))

# Numeric comparisons (`greater` is original; `less`/`less_equal`/`greater_equal`
# are Nim-port additions). They require number operands, like the original.
proc greaterFunction(args: seq[int]): Value =
  boolV(numAt(args[0], "greater") > numAt(args[1], "greater"))

proc lessFunction(args: seq[int]): Value =
  boolV(numAt(args[0], "less") < numAt(args[1], "less"))

proc lessEqualFunction(args: seq[int]): Value =
  boolV(numAt(args[0], "less_equal") <= numAt(args[1], "less_equal"))

proc greaterEqualFunction(args: seq[int]): Value =
  boolV(numAt(args[0], "greater_equal") >= numAt(args[1], "greater_equal"))

# ---- list & random words -----------------------------------------------------
# A `list` is an ordered sequence of values -- the "array" half of Lua's
# tables, which the original Nim port had dropped. Indexes are 0-based, so a
# position on a game grid is `list col row` and reads back with `get_at`.
# `random n` returns a random integer in [0, n).

proc listFunction(args: seq[int]): Value =
  listV(newSeq[Value]())

proc pushFunction(args: seq[int]): Value =
  let lst = evaluateWord(args[0])
  if lst.kind != vkList:
    raise newException(PangError, "push expects a list, got: " & render(lst))
  lst.l.add evaluateWord(args[1])
  return lst

proc popFunction(args: seq[int]): Value =
  let lst = evaluateWord(args[0])
  if lst.kind != vkList:
    raise newException(PangError, "pop expects a list, got: " & render(lst))
  if lst.l.len == 0:
    return nilV()
  result = lst.l[^1]
  discard lst.l.pop()

proc lenFunction(args: seq[int]): Value =
  let lst = evaluateWord(args[0])
  if lst.kind != vkList:
    raise newException(PangError, "len expects a list, got: " & render(lst))
  numV(float(lst.l.len))

proc getAtFunction(args: seq[int]): Value =
  let lst = evaluateWord(args[0])
  let idx = evaluateWord(args[1])
  if lst.kind != vkList:
    raise newException(PangError, "get_at expects a list, got: " & render(lst))
  if idx.kind != vkNum:
    raise newException(PangError, "get_at expects a number index, got: " & render(idx))
  let i = idx.n.int
  if i < 0 or i >= lst.l.len:
    return nilV()
  return lst.l[i]

proc setAtFunction(args: seq[int]): Value =
  let lst = evaluateWord(args[0])
  let idx = evaluateWord(args[1])
  let val = evaluateWord(args[2])
  if lst.kind != vkList:
    raise newException(PangError, "set_at expects a list, got: " & render(lst))
  if idx.kind != vkNum:
    raise newException(PangError, "set_at expects a number index, got: " & render(idx))
  let i = idx.n.int
  if i < 0 or i >= lst.l.len:
    raise newException(PangError, "set_at index out of range: " & $i)
  lst.l[i] = val
  return val

proc insertFunction(args: seq[int]): Value =
  let lst = evaluateWord(args[0])
  let idx = evaluateWord(args[1])
  let val = evaluateWord(args[2])
  if lst.kind != vkList:
    raise newException(PangError, "insert expects a list, got: " & render(lst))
  if idx.kind != vkNum:
    raise newException(PangError, "insert expects a number index, got: " & render(idx))
  let i = idx.n.int
  if i < 0 or i > lst.l.len:
    raise newException(PangError, "insert index out of range: " & $i)
  lst.l.insert(val, i)
  return lst

proc randomFunction(args: seq[int]): Value =
  let n = numAt(args[0], "random")
  if n <= 0.0:
    raise newException(PangError, "random expects a positive bound")
  numV(float(rand(int(n) - 1)))

proc getFunction(args: seq[int]): Value =
  # `get "name"` -- read a variable from the top frame's locals (nil if unset,
  # with a note to stdout, matching the original).
  let varName = evaluateWord(args[0]).s
  let vars = callStack[^1].vars
  if vars.hasKey(varName):
    return vars[varName]
  echo "nil returning from get_function()"
  return nilV()

proc setFunction(args: seq[int]): Value =
  # `set "name" <value>` -- write into the top frame's locals.
  let varName = evaluateWord(args[0]).s
  let varValue = evaluateWord(args[1])
  callStack[^1].vars[varName] = varValue
  return nilV()

proc incrementFunction(args: seq[int]): Value =
  # `increment "name"` -- `vars[name] = vars[name] + 1` in place, returning the
  # new value (handy as a loop counter).
  let varName = evaluateWord(args[0]).s
  let vars = callStack[^1].vars
  let cur = vars.getOrDefault(varName, nilV())
  if cur.kind != vkNum:
    raise newException(PangError, "increment expects a number variable, got: " & render(cur))
  vars[varName] = numV(cur.n + 1.0)
  return vars[varName]

# `variable_get`/`variable_set` operate on an explicit `namespace` value (a
# table handed out by the `namespace` word), so a word can deliberately mutate
# another scope's variables.
proc variableGetFunction(args: seq[int]): Value =
  let ns = evaluateWord(args[0])
  let varName = evaluateWord(args[1]).s
  if ns.kind != vkTable:
    raise newException(PangError, "variable_get expects a namespace")
  return ns.t.getOrDefault(varName, nilV())

proc variableSetFunction(args: seq[int]): Value =
  let ns = evaluateWord(args[0])
  let varName = evaluateWord(args[1]).s
  let varValue = evaluateWord(args[2])
  if ns.kind != vkTable:
    raise newException(PangError, "variable_set expects a namespace")
  ns.t[varName] = varValue
  return nilV()

proc namespaceFunction(args: seq[int]): Value =
  # `namespace` -- return the current frame's variables table, to pass to
  # `variable_get`/`variable_set`.
  tableV(callStack[^1].vars)
proc defineWordFunction(args: seq[int]): Value =
  # `define_word "name" <arity> <body>` -- add a new word to `wordDefinitions`.
  # This is the language's function-definition mechanism: `body` is just a
  # phrase (often a `do ... end` block) stored by index for later evaluation.
  let name = evaluateWord(args[0]).s
  let arity = evaluateWord(args[1]).n.int
  let bodyIndex = args[2]
  let wordFn = proc(wordArgs: seq[int]): Value =
    # Called whenever the new word is used. Evaluate its arguments eagerly
    # into a fresh frame, run the body, and pop the frame (lexical scoping).
    var valueArgs: seq[Value] = @[]
    for wa in wordArgs:
      valueArgs.add evaluateWord(wa)
    var returned = nilV()
    callStack.add Frame(args: valueArgs, vars: newTable[string, Value]())
    try:
      returned = evaluateWord(bodyIndex)
    except PangSignal as s:
      case s.kind
      of skReturn: returned = s.value  # `return` becomes this word's result
      of skBreak: raise newException(PangError, "break outside loop")
      of skContinue: raise newException(PangError, "continue outside loop")
    finally:
      discard callStack.pop()          # always unwind the frame
    return returned
  wordDefinitions[name] = Word(arity: arity, fn: wordFn)
  return nilV()

proc argumentFunction(args: seq[int]): Value =
  # `argument <n>` -- read the n-th (1-based) argument of the current word from
  # the top frame. Out-of-range reads nil, like the original.
  let idx = evaluateWord(args[0]).n.int
  let frame = callStack[^1]
  if idx >= 1 and idx <= frame.args.len:
    return frame.args[idx - 1]
  return nilV()

proc listWordDefinitionsFunction(args: seq[int]): Value =
  # `?` -- dump every defined word and its arity (the built-in "help").
  for word, wd in wordDefinitions:
    stdout.write word & "<" & $wd.arity & " "
  stdout.write "\n"
  return nilV()

# `dont <phrase>` -- takes one argument but evaluates nothing (a way to
# comment out a phrase without deleting it).
proc dontFunction(args: seq[int]): Value = nilV()

# `pass` -- an explicit no-op, used as an `if`/`conditional` branch filler.
proc passFunction(args: seq[int]): Value = nilV()

# ---- path helpers (mirroring the original Lua ones) ------------------------
# Tiny, dependency-light path utilities so file includes resolve relative to
# the *including* file rather than the process working directory.

proc pathIsAbsolute(path: string): bool =
  # A leading '/' (or a Windows "C:" drive) marks an absolute path.
  if path.len > 0 and path[0] == '/':
    return true
  if path.len >= 2 and path[0].isAlphaAscii and path[1] == ':' and
      (path.len == 2 or path[2] in {'/', '\\'}):
    return true
  return false

proc pathDirname(path: string): string =
  # Everything up to the last '/' (normalising backslashes first), or "." when
  # there is no directory part.
  let normalized = path.replace('\\', '/')
  var last = -1
  for i in 0 ..< normalized.len:
    if normalized[i] == '/':
      last = i
  if last < 0:
    return "."
  if last == 0:
    return "/"
  return normalized[0 ..< last]

proc pathJoin(base, name: string): string =
  # Join a directory and a name with exactly one '/' between them.
  if base == "" or base == ".":
    return name
  if base[^1] == '/':
    return base & name
  return base & "/" & name

proc resolveWordsFileName(fileName: string): string =
  # Absolute paths pass through; relative ones are resolved against the top of
  # the include-directory stack (the directory of the file currently loading).
  if pathIsAbsolute(fileName):
    return fileName
  if fileDirStack.len == 0:
    return fileName
  return pathJoin(fileDirStack[^1], fileName)

# ---- tokenizer / program execution ----------------------------------------

const
  # Unicode-aware syntax delimiters: the ASCII forms plus full-width / curly
  # aliases (＃ comments, “ ” and 「 」 strings) so non-Latin scripts feel native.
  rnDQuote    = Rune(34)      # double quote
  rnBackslash = Rune(92)      # backslash
  rnHash      = Rune(35)      # hash (comment)
  rnFullHash  = Rune(0xFF03)  # fullwidth hash (comment alias)
  rnNewline   = Rune(10)      # newline
  rnN         = Rune(110)     # 'n'
  rnT         = Rune(116)     # 't'
  rnLdquo     = Rune(0x201C)  # left double quotation mark
  rnRdquo     = Rune(0x201D)  # right double quotation mark
  rnCornerL   = Rune(0x300C)  # left corner bracket
  rnCornerR   = Rune(0x300D)  # right corner bracket

proc programWords(program: string) =
  # Tokenize `program` into the global `words`/`stringLiterals`/`wordLines`
  # sequences. One rune scan handles: `#`/`＃` line comments, quoted string
  # literals (including “…” and 「…」) with escapes, whitespace (incl. ideographic
  # space), and the syntax sugar described below.
  #
  # The helpers are `template`s (not nested `proc`s) so they inline directly
  # into this scope and share `token`/`quoted`/`line` -- mirroring how the
  # original Lua upvalues shared those locals, and avoiding a Nim closure
  # capture of mutable string buffers.
  var token = ""            # chars of the word currently being read
  var quoted = ""           # chars of the string literal currently being read
  var inString = false
  var escaping = false
  var inComment = false
  var line = 1              # 1-based source line, tracked for error messages
  var stringClose = rnDQuote # delimiter that closes the current string literal

  template pushWord(w: string, isStr: bool) =
    # Append one token (and whether it is a string literal) to the globals.
    words.add w
    stringLiterals.add isStr
    wordLines.add line

  template flushToken() =
    # Emit the pending `token`, rewriting the four sugar forms on the way out:
    #   $name -> get "name"    @n -> argument n    name= -> set "name" value
    #   { -> do                } -> end
    if token.len > 0:
      let w = token
      token = ""
      if w.len > 1 and w[0] == '$':
        pushWord(tr("get"), false)
        pushWord(w[1 .. ^1], true)      # "name" is a string literal
      elif w.len > 1 and w[0] == '@':
        pushWord(tr("argument"), false)
        pushWord(w[1 .. ^1], false)     # "n" stays a plain (number) token
      elif w.len > 1 and w[^1] == '=':
        pushWord(tr("set"), false)
        pushWord(w[0 .. ^2], true)      # "name" is a string literal
      elif w == "{":
        pushWord(tr("do"), false)
      elif w == "}":
        pushWord(tr("end"), false)
      else:
        pushWord(w, false)

  for r in program.runes:
    if r == rnNewline:
      line += 1                        # count lines across the whole program
    if inComment:
      if r == rnNewline:
        inComment = false              # a comment ends at end of line
    elif inString:
      if escaping:
        case r                         # resolve the escaped character
        of rnDQuote: quoted.add "\""
        of rnBackslash: quoted.add "\\"
        of rnN: quoted.add "\n"
        of rnT: quoted.add "\t"
        else: raise newException(PangError, "invalid escape sequence: \\" & r.toUTF8)
        escaping = false
      elif r == rnBackslash:
        escaping = true
      elif r == stringClose:
        pushWord(quoted, true)         # end of string -> emit as a literal
        quoted = ""
        inString = false
      else:
        quoted.add r.toUTF8            # ordinary char inside the string
    elif r == rnHash or r == rnFullHash:
      flushToken()                     # `#` / `＃` begins a line comment
      inComment = true
    elif r.isWhiteSpace():
      flushToken()                     # whitespace ends the current word
    elif r == rnDQuote or r == rnLdquo or r == rnCornerL:
      flushToken()                     # begin a string literal
      inString = true
      if r == rnDQuote: stringClose = rnDQuote
      elif r == rnLdquo: stringClose = rnRdquo
      else: stringClose = rnCornerR
    else:
      token.add r.toUTF8               # accumulate ordinary word chars

  if escaping:
    raise newException(PangError, "unterminated escape sequence in string literal")
  if inString:
    raise newException(PangError, "unterminated string literal")
  flushToken()                         # emit any final token without trailing ws

proc executeProgram(program: string) =
  # Run one chunk of source. It is wrapped in an implicit `do ... end` block
  # so `evaluateWord` always has a single phrase to evaluate, then the result
  # is discarded. A `return` at top level is ignored; `break`/`continue` at
  # top level are errors.
  let wrapped = tr("do") & " " & program & " " & tr("end")
  let start = words.len              # index of the first token we add
  programWords(wrapped)
  if words.len == start:             # nothing to do (empty/comment-only)
    return
  try:
    discard evaluateWord(start)
  except PangSignal as s:
    case s.kind
    of skReturn: discard             # top-level `return` just stops the program
    of skBreak: raise newException(PangError, "break outside loop")
    of skContinue: raise newException(PangError, "continue outside loop")

proc executeWordsFile(fileName: string) =
  # Load and run a `.words`/`.parole` file (used by the `!` word). Relative
  # includes resolve against the including file's directory; as a fallback
  # (for backwards compatibility) we also try the raw name from the cwd.
  var resolved = resolveWordsFileName(fileName)
  var content = ""
  var opened = false
  try:
    content = readFile(resolved)
    opened = true
  except IOError:
    if resolved != fileName:
      try:
        content = readFile(fileName)
        resolved = fileName
        opened = true
      except IOError:
        discard
  if not opened:
    raise newException(PangError, "cannot open words file: " & fileName)
  # Push the file's directory so nested includes resolve relative to it, then
  # always pop it (even if the program errors) via `finally`.
  fileDirStack.add pathDirname(resolved)
  try:
    executeProgram(content)
  finally:
    discard fileDirStack.pop()

proc executeWordsFileFunction(args: seq[int]): Value =
  # `! "file.words"` -- the file-include word (not translated, like the
  # original).
  let fileName = evaluateWord(args[0]).s
  executeWordsFile(fileName)
  return nilV()

proc readExecuteLoop() =
  # The REPL: read a line, run it, repeat -- until EOF or the `exit` word.
  while true:
    var line: string
    if not stdin.readLine(line):
      break
    if line == tr("exit"):
      break
    executeProgram(line)

proc commandPromptFunction(args: seq[int]): Value =
  # `command_prompt` -- enter the REPL from inside a program.
  readExecuteLoop()
  return nilV()

when defined(sdl):
  var
    sdlWindows = initTable[int, ptr SDL_Window]()
    sdlRenderers = initTable[int, ptr SDL_Renderer]()
    sdlNextHandle = 0
    sdlLastEvent: SDL_Event
    sdlLastEventValid = false

  proc newWindowHandle(w: ptr SDL_Window): int =
    result = sdlNextHandle
    inc sdlNextHandle
    sdlWindows[result] = w

  proc newRendererHandle(r: ptr SDL_Renderer): int =
    result = sdlNextHandle
    inc sdlNextHandle
    sdlRenderers[result] = r

  proc getWindow(h: int): ptr SDL_Window =
    if not sdlWindows.hasKey(h):
      raise newException(PangError, "sdl: unknown window handle " & $h)
    result = sdlWindows[h]

  proc getRenderer(h: int): ptr SDL_Renderer =
    if not sdlRenderers.hasKey(h):
      raise newException(PangError, "sdl: unknown renderer handle " & $h)
    result = sdlRenderers[h]

  # Constant words (event types / keycodes) share one closure factory.
  proc constWord(n: float): Word =
    Word(arity: 0, fn: proc(args: seq[int]): Value = numV(n))

  proc sdlInitFunction(args: seq[int]): Value =
    boolV(SDL_Init(SDL_INIT_VIDEO))

  proc sdlCreateWindowFunction(args: seq[int]): Value =
    let title = evaluateWord(args[0]).s
    let win = SDL_CreateWindow(title.cstring, cint(numAt(args[1], "sdl_create_window")),
                               cint(numAt(args[2], "sdl_create_window")), 0'u64)
    if win.isNil:
      raise newException(PangError, "SDL_CreateWindow failed: " & $SDL_GetError())
    numV(float(newWindowHandle(win)))

  proc sdlCreateRendererFunction(args: seq[int]): Value =
    let ren = SDL_CreateRenderer(getWindow(numAt(args[0], "sdl_create_renderer").int), nil)
    if ren.isNil:
      raise newException(PangError, "SDL_CreateRenderer failed: " & $SDL_GetError())
    numV(float(newRendererHandle(ren)))

  proc sdlSetDrawColorFunction(args: seq[int]): Value =
    let ren = getRenderer(numAt(args[0], "sdl_set_draw_color").int)
    discard SDL_SetRenderDrawColor(ren, uint8(numAt(args[1], "sdl_set_draw_color")),
      uint8(numAt(args[2], "sdl_set_draw_color")), uint8(numAt(args[3], "sdl_set_draw_color")),
      uint8(numAt(args[4], "sdl_set_draw_color")))
    nilV()

  proc sdlRenderClearFunction(args: seq[int]): Value =
    discard SDL_RenderClear(getRenderer(numAt(args[0], "sdl_render_clear").int))
    nilV()

  proc sdlFillRectFunction(args: seq[int]): Value =
    let ren = getRenderer(numAt(args[0], "sdl_fill_rect").int)
    var rect = SDL_FRect(x: cfloat(numAt(args[1], "sdl_fill_rect")),
                         y: cfloat(numAt(args[2], "sdl_fill_rect")),
                         w: cfloat(numAt(args[3], "sdl_fill_rect")),
                         h: cfloat(numAt(args[4], "sdl_fill_rect")))
    discard SDL_RenderFillRect(ren, addr rect)
    nilV()

  proc sdlPresentFunction(args: seq[int]): Value =
    discard SDL_RenderPresent(getRenderer(numAt(args[0], "sdl_present").int))
    nilV()

  proc sdlSetWindowTitleFunction(args: seq[int]): Value =
    let title = evaluateWord(args[1]).s
    discard SDL_SetWindowTitle(getWindow(numAt(args[0], "sdl_set_window_title").int), title.cstring)
    nilV()

  proc sdlTicksFunction(args: seq[int]): Value =
    numV(float(SDL_GetTicks()))

  proc sdlPollEventFunction(args: seq[int]): Value =
    if SDL_PollEvent(addr sdlLastEvent):
      sdlLastEventValid = true
      numV(float(sdlLastEvent.typeVal))
    else:
      nilV()

  proc sdlEventKeyFunction(args: seq[int]): Value =
    if sdlLastEventValid:
      numV(float(sdlLastEvent.key.key))
    else:
      nilV()

  proc sdlDestroyRendererFunction(args: seq[int]): Value =
    let h = numAt(args[0], "sdl_destroy_renderer").int
    SDL_DestroyRenderer(getRenderer(h))
    sdlRenderers.del(h)
    nilV()

  proc sdlDestroyWindowFunction(args: seq[int]): Value =
    let h = numAt(args[0], "sdl_destroy_window").int
    SDL_DestroyWindow(getWindow(h))
    sdlWindows.del(h)
    nilV()

  proc sdlQuitFunction(args: seq[int]): Value =
    SDL_Quit()
    nilV()

  proc sdlErrorFunction(args: seq[int]): Value =
    strV($SDL_GetError())

  proc registerSdlBuiltins() =
    wordDefinitions[tr("sdl_init")] = Word(arity: 0, fn: sdlInitFunction)
    wordDefinitions[tr("sdl_create_window")] = Word(arity: 3, fn: sdlCreateWindowFunction)
    wordDefinitions[tr("sdl_create_renderer")] = Word(arity: 1, fn: sdlCreateRendererFunction)
    wordDefinitions[tr("sdl_set_draw_color")] = Word(arity: 5, fn: sdlSetDrawColorFunction)
    wordDefinitions[tr("sdl_render_clear")] = Word(arity: 1, fn: sdlRenderClearFunction)
    wordDefinitions[tr("sdl_fill_rect")] = Word(arity: 5, fn: sdlFillRectFunction)
    wordDefinitions[tr("sdl_present")] = Word(arity: 1, fn: sdlPresentFunction)
    wordDefinitions[tr("sdl_set_window_title")] = Word(arity: 2, fn: sdlSetWindowTitleFunction)
    wordDefinitions[tr("sdl_ticks")] = Word(arity: 0, fn: sdlTicksFunction)
    wordDefinitions[tr("sdl_poll_event")] = Word(arity: 0, fn: sdlPollEventFunction)
    wordDefinitions[tr("sdl_event_key")] = Word(arity: 0, fn: sdlEventKeyFunction)
    wordDefinitions[tr("sdl_destroy_renderer")] = Word(arity: 1, fn: sdlDestroyRendererFunction)
    wordDefinitions[tr("sdl_destroy_window")] = Word(arity: 1, fn: sdlDestroyWindowFunction)
    wordDefinitions[tr("sdl_quit")] = Word(arity: 0, fn: sdlQuitFunction)
    wordDefinitions[tr("sdl_error")] = Word(arity: 0, fn: sdlErrorFunction)

    wordDefinitions[tr("sdl_init_video")] = constWord(float(SDL_INIT_VIDEO))
    wordDefinitions[tr("sdl_event_quit")] = constWord(float(SDL_EVENT_QUIT))
    wordDefinitions[tr("sdl_event_window_close")] = constWord(float(SDL_EVENT_WINDOW_CLOSE_REQUESTED))
    wordDefinitions[tr("sdl_event_key_down")] = constWord(float(SDL_EVENT_KEY_DOWN))

    wordDefinitions[tr("sdl_key_escape")] = constWord(float(SDLK_ESCAPE))
    wordDefinitions[tr("sdl_key_return")] = constWord(float(SDLK_RETURN))
    wordDefinitions[tr("sdl_key_space")] = constWord(float(SDLK_SPACE))
    wordDefinitions[tr("sdl_key_r")] = constWord(float(SDLK_R))
    wordDefinitions[tr("sdl_key_x")] = constWord(float(SDLK_X))
    wordDefinitions[tr("sdl_key_z")] = constWord(float(SDLK_Z))
    wordDefinitions[tr("sdl_key_left")] = constWord(float(SDLK_LEFT))
    wordDefinitions[tr("sdl_key_right")] = constWord(float(SDLK_RIGHT))
    wordDefinitions[tr("sdl_key_down")] = constWord(float(SDLK_DOWN))
    wordDefinitions[tr("sdl_key_up")] = constWord(float(SDLK_UP))

proc registerBuiltins() =
  # Install every built-in word into `wordDefinitions`. Names go through `tr`,
  # so in Italian mode the same words are registered under their Italian
  # names; `?`, `!` and `namespace` are registered literally (shared across
  # both languages).
  wordDefinitions[tr("nil")] = Word(arity: 0, fn: nilFunction)
  wordDefinitions[tr("else")] = Word(arity: 0, fn: elseFunction)
  wordDefinitions[tr("conditional")] = Word(arity: 1, fn: conditionalFunction)
  wordDefinitions[tr("return")] = Word(arity: 1, fn: returnFunction)
  wordDefinitions[tr("break")] = Word(arity: 1, fn: breakFunction)
  wordDefinitions[tr("continue")] = Word(arity: 0, fn: continueFunction)
  wordDefinitions[tr("set")] = Word(arity: 2, fn: setFunction)
  wordDefinitions[tr("get")] = Word(arity: 1, fn: getFunction)
  wordDefinitions[tr("variable_set")] = Word(arity: 3, fn: variableSetFunction)
  wordDefinitions[tr("variable_get")] = Word(arity: 2, fn: variableGetFunction)
  wordDefinitions["namespace"] = Word(arity: 0, fn: namespaceFunction)
  wordDefinitions[tr("print")] = Word(arity: 1, fn: printFunction)
  wordDefinitions[tr("read_text")] = Word(arity: 0, fn: readTextFunction)
  wordDefinitions[tr("to_number")] = Word(arity: 1, fn: toNumberFunction)
  wordDefinitions[tr("add")] = Word(arity: 2, fn: addFunction)
  wordDefinitions[tr("subtract")] = Word(arity: 2, fn: subtractFunction)
  wordDefinitions[tr("multiply")] = Word(arity: 2, fn: multiplyFunction)
  wordDefinitions[tr("divide")] = Word(arity: 2, fn: divideFunction)
  wordDefinitions[tr("concat")] = Word(arity: 2, fn: concatFunction)
  wordDefinitions[tr("true")] = Word(arity: 0, fn: trueFunction)
  wordDefinitions[tr("false")] = Word(arity: 0, fn: falseFunction)
  wordDefinitions[tr("if")] = Word(arity: 3, fn: ifFunction)
  wordDefinitions[tr("while")] = Word(arity: 2, fn: whileFunction)
  wordDefinitions[tr("repeat")] = Word(arity: 2, fn: repeatFunction)
  wordDefinitions[tr("not")] = Word(arity: 1, fn: notFunction)
  wordDefinitions[tr("equal")] = Word(arity: 2, fn: equalFunction)
  wordDefinitions[tr("modulus")] = Word(arity: 2, fn: modulusFunction)
  wordDefinitions[tr("greater")] = Word(arity: 2, fn: greaterFunction)
  wordDefinitions[tr("less")] = Word(arity: 2, fn: lessFunction)
  wordDefinitions[tr("less_equal")] = Word(arity: 2, fn: lessEqualFunction)
  wordDefinitions[tr("greater_equal")] = Word(arity: 2, fn: greaterEqualFunction)
  wordDefinitions["?"] = Word(arity: 0, fn: listWordDefinitionsFunction)
  wordDefinitions["!"] = Word(arity: 1, fn: executeWordsFileFunction)
  wordDefinitions[tr("dont")] = Word(arity: 1, fn: dontFunction)
  wordDefinitions[tr("pass")] = Word(arity: 0, fn: passFunction)
  wordDefinitions[tr("define_word")] = Word(arity: 3, fn: defineWordFunction)
  wordDefinitions[tr("argument")] = Word(arity: 1, fn: argumentFunction)
  wordDefinitions[tr("command_prompt")] = Word(arity: 0, fn: commandPromptFunction)
  wordDefinitions[tr("increment")] = Word(arity: 1, fn: incrementFunction)
  wordDefinitions[tr("list")] = Word(arity: 0, fn: listFunction)
  wordDefinitions[tr("push")] = Word(arity: 2, fn: pushFunction)
  wordDefinitions[tr("pop")] = Word(arity: 1, fn: popFunction)
  wordDefinitions[tr("len")] = Word(arity: 1, fn: lenFunction)
  wordDefinitions[tr("get_at")] = Word(arity: 2, fn: getAtFunction)
  wordDefinitions[tr("set_at")] = Word(arity: 3, fn: setAtFunction)
  wordDefinitions[tr("insert")] = Word(arity: 3, fn: insertFunction)
  wordDefinitions[tr("random")] = Word(arity: 1, fn: randomFunction)
  when defined(sdl):
    registerSdlBuiltins()

proc main() =
  # Entry point. Parse the optional leading "italian" argument, install the
  # built-ins, then either run a file, or read stdin (`-`), or start the REPL.
  var params = commandLineParams()
  if params.len > 0 and params[0] == "italian":
    language = "italian"
    params.delete(0)
  # Running a `.parole` file automatically switches to Italian mode, so
  # `./pangea italian file.parole` and `./pangea file.parole` are equivalent.
  if params.len > 0 and params[0] != "-" and params[0].endsWith(".parole"):
    language = "italian"
  randomize()               # seed the RNG used by the `random` word
  registerBuiltins()
  echo tr("pang version: ") & pangVersion
  echo "? for help"
  if params.len > 0:
    if params[0] == "-":
      readExecuteLoop()
    else:
      executeWordsFile(params[0])
      if params.len > 1 and params[1] == "-":
        readExecuteLoop()          # run the file, then drop into the REPL
  else:
    readExecuteLoop()
  echo "bye"

when isMainModule:
  main()
