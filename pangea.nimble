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
