# Makefile — build the interpreter and run every lesson and test.
#
#   make build            compile src/pangea.nim -> ./pangea
#   make lessons          run every lesson (stages 1–9)
#   make test             run all English + Italian tests
#   make clean            remove the compiled binary

PANGEA := ./pangea

.PHONY: build lessons test clean

build:
	nimble build

lessons: build
	bash bin/bash/run-lessons.bash

test: build
	bash bin/bash/test-nim-english.bash
	bash bin/bash/test-nim-italian.bash

clean:
	rm -f pangea
