PY = .venv/bin/python
TK2000_SRC ?= ../tk2000/src
SDL_INC    ?= /opt/homebrew/include/SDL2
SDL_LIB    ?= /opt/homebrew/lib
EMU_SRC     = Bus.cpp Cpu6502.cpp Rom.cpp Ram.cpp Video.cpp Audio.cpp Keyboard.cpp Tape.cpp Disk.cpp

all: build/garrafao.ct2 build/garrafao.dsk dist

# what a player needs: the tape, the disk and the instructions (dist/INSTRUCOES.txt)
dist: build/garrafao.ct2 build/garrafao.dsk
	mkdir -p dist
	cp build/garrafao.ct2 build/garrafao.dsk dist/

.PHONY: dist disk

build/court.lz build/three.inc: tools/mkcourt.py tools/mockup.py tools/tkimg.py tools/lz.py
	mkdir -p build
	$(PY) tools/mkcourt.py build/court.lz build/court.png

build/sprites.inc: tools/mksprites.py tools/tkimg.py
	mkdir -p build
	$(PY) tools/mksprites.py $@ build/sprites.png

build/text.inc: tools/mktext.py tools/font.py tools/tkimg.py tools/lz.py
	mkdir -p build
	$(PY) tools/mktext.py $@ build/menu.png

build/title.inc: tools/mktitle.py tools/mktext.py tools/mksprites.py tools/font.py tools/tkimg.py tools/lz.py
	mkdir -p build
	$(PY) tools/mktitle.py $@ build/title.png

build/sounds.inc: tools/mksounds.py
	mkdir -p build
	$(PY) tools/mksounds.py $@

build/garrafao.bin: src/*.s cfg/garrafao.cfg build/court.lz build/three.inc build/sprites.inc build/text.inc build/sounds.inc build/title.inc
	ca65 -g -I src -I . $(CAFLAGS) -o build/main.o -l build/main.lst src/main.s
	ld65 -C cfg/garrafao.cfg -m build/garrafao.map -Ln build/garrafao.lbl -o $@ build/main.o

build/garrafao.ct2: build/garrafao.bin tools/mkct2.py
	$(PY) tools/mkct2.py build/garrafao.bin 0x4000 0x4000 GARRAF $@

# the disk: the same program, booted by the disk interface (CALL 49408)
disk: build/garrafao.dsk

build/garrafao.dsk: build/garrafao.bin tools/mkdsk.py tools/boot.s tools/raw.cfg
	$(PY) tools/mkdsk.py $@ build/garrafao.bin@4000 4000

build/run: tools/harness/run.cpp $(addprefix $(TK2000_SRC)/,$(EMU_SRC))
	c++ -std=c++17 -O2 -w -I$(TK2000_SRC) -I$(SDL_INC) -include $(TK2000_SRC)/pch.h \
		tools/harness/run.cpp $(addprefix $(TK2000_SRC)/,$(EMU_SRC)) -L$(SDL_LIB) -lSDL2 -o $@

# a screenshot of the real program in the emulator
shot: build/garrafao.ct2 build/run
	./build/run build/garrafao.ct2 -t 40 -s 39:build/shot.ppm > /dev/null
	$(PY) -c "from PIL import Image; Image.open('build/shot.ppm').resize((560, 384)).save('build/shot.png')"
