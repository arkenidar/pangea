# Makefile — build the interpreter and run every lesson and test.
#
#   make build            compile src/pangea.nim -> ./pangea
#   make lessons          run every lesson (stages 1–9)
#   make test             run all English + Italian + Chinese tests
#   make sdl3-win         cross-compile SDL3 for Windows (one-time, sudo)
#   make sdl-win          cross-compile pangea_sdl.exe for Windows
#   make termux           build natively in Termux (Android)
#   make clean            remove the compiled binaries

PANGEA := ./pangea

.PHONY: build lessons test sdl3-win sdl-win termux clean

build:
	nimble build

lessons: build
	bash bin/bash/run-lessons.bash

test: build
	bash bin/bash/test-nim-english.bash
	bash bin/bash/test-nim-italian.bash
	bash bin/bash/test-nim-zh.bash

sdl3-win:
	bash bin/bash/sdl3-windows.bash

sdl-win:
	bash bin/bash/build-windows.bash

termux:
	bash bin/bash/build-termux.bash

clean:
	rm -f pangea pangea_sdl pangea_sdl.exe pangea_sdl_console.exe
