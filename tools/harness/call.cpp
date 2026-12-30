// Calls routines of a TK2000 program on the emulator's 6502, one call per input line, and prints
// what they left in registers and memory, with the cycles they took. Use it to test the game's
// own routines against a reference (in JavaScript, Python...) without driving the game by keys.
//
//   call PROGRAM.bin LOAD_ADDRESS < cases.txt
//   each line:  ENTRY [a:HH] [w:ADDR:HEXBYTES]... [r:ADDR:LEN]...      (all numbers in hex)
//               ENTRY: the routine (from the ld65 label file: ld65 -Ln build/prog.lbl ...)
//               a:HH: the A register on entry; w: memory written before the call; r: read after
//   output:     CYCLES A X Y P [one hex string per r:, in order]
//
// Every line starts from the same memory: the program as loaded, everything else zero (state
// does not leak from one case to the next). The ROM is NOT present: routines that call the ROM
// (COUT, HOME, the tape loader) cannot be tested here; use the headless runner (run.cpp) for
// those. Build (cc65 not needed, the emulator sources are):
//   c++ -std=c++17 -O2 -w -I$EMU/src -I/opt/homebrew/include/SDL2 -include $EMU/src/pch.h \
//       tools/harness/call.cpp $EMU/src/{Bus,Cpu6502,Rom,Ram}.cpp -L/opt/homebrew/lib -lSDL2 \
//       -o build/call
#include "pch.h"
#include "Bus.h"
#define private public                  // (test tool only: reads the CPU registers)
#include "Cpu6502.h"
#undef private
#include "Rom.h"
#include "Ram.h"
#include <iostream>
#include <sstream>
#include <vector>

struct SRamLayout { void* vtable; byte ram[0x10000]; };
CBus bus;
CCpu6502 cpu{ bus };
CRam ramDev{ bus };
byte* ram = reinterpret_cast<SRamLayout*>(&ramDev)->ram;
CRom rom{ bus, ram };

int main(int argc, char** argv) {
	if (argc < 3) {
		fprintf(stderr, "usage: call PROGRAM.bin LOAD_ADDRESS < cases\n");
		return 2;
	}
	FILE* f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 1; }
	int load = (int)strtol(argv[2], nullptr, 16);
	static byte image[0x10000];
	fread(image + load, 1, 0x10000 - load, f);
	fclose(f);
	rom.read(0xC05B, 0);                        // RAM under the ROM: the reset vector is ours
	std::string line;
	while (std::getline(std::cin, line)) {
		if (line.empty()) continue;
		memcpy(ram, image, sizeof(image));
		std::istringstream in(line);
		std::string entryHex;
		in >> entryHex;
		word entry = (word)strtol(entryHex.c_str(), nullptr, 16);
		byte a = 0;
		std::vector<std::pair<int, int>> reads;
		for (std::string op; in >> op; ) {
			if (op[0] == 'a') { a = (byte)strtol(op.substr(2).c_str(), nullptr, 16); continue; }
			auto c1 = op.find(':', 2);
			int addr = (int)strtol(op.substr(2, c1 - 2).c_str(), nullptr, 16);
			std::string arg = op.substr(c1 + 1);
			if (op[0] == 'w') {
				for (size_t i = 0; i + 1 < arg.size(); i += 2) ram[addr + i / 2] = (byte)std::stoi(arg.substr(i, 2), nullptr, 16);
			} else {
				reads.push_back({ addr, atoi(arg.c_str()) });
			}
		}
		// at $0200: LDA #a / JSR entry / PHP / PLA / STA $02FE / LDA #1 / STA $02FF / JMP *
		// (registers are read after the PHP/PLA: P is saved to $02FE; A X Y as the routine left
		// them are captured by stopping right after the JSR returns)
		byte code[] = { 0xA9, a, 0x20, (byte)(entry & 0xFF), (byte)(entry >> 8),
			0x08, 0xEA, 0xA9, 0x01, 0x8D, 0xFF, 0x02, 0x4C, 0x0C, 0x02 };
		memcpy(ram + 0x200, code, sizeof(code));
		ram[0x2FF] = 0;
		ram[0xFFFC] = 0x00; ram[0xFFFD] = 0x02;
		cpu.reset();
		uint64_t start = cpu.getCumulativeCycles(), limit = start + 2000000000ULL;
		byte ra = 0, rx = 0, ry = 0;
		bool returned = false;
		while (!ram[0x2FF] && cpu.getCumulativeCycles() < limit) {
			if (!returned && cpu.mRegPC.value == 0x0205) {   // back from the JSR: the registers
				returned = true;
				ra = cpu.mRegA; rx = cpu.mRegX; ry = cpu.mRegY;
			}
			cpu.executeOpcode();
		}
		byte p = ram[0x0100 + (byte)(cpu.mRegS + 1)];          // the PHP'd status
		printf("%llu %02X %02X %02X %02X", (unsigned long long)(cpu.getCumulativeCycles() - start), ra, rx, ry, p);
		for (auto& [addr, len] : reads) {
			printf(" ");
			for (int i = 0; i < len; i++) printf("%02X", ram[(addr + i) & 0xFFFF]);
		}
		printf("\n");
		fflush(stdout);
	}
	return 0;
}
