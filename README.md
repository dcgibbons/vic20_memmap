# VIC-20 Memory Map Tester

This project is a simple 6502 assembly program for the VIC-20 that detects and reports the installed RAM by probing memory blocks. It's built using the cc65 toolchain and targets bare-metal or emulator environments like VICE.

## Requirements

* cc65 installed (includes cl65 compiler).
* Make (for building via the Makefile).
* Optional: VICE emulator (xvic) for testing.

## Building

1. Clone the repository
```
git clone https://github.com/yourusername/vic20-memory-tester.git
cd vic20-memory-tester
```

2. Build the project using the supplied Makefile:
```
make
```

This will compile the assembly sources with cl65 and link them into a runnable binary (e.g., memory_tester.prg).If you need to clean the build artifacts: `make clean`.

## Usage

1. Run the binary in the VICE VIC-20 emulator:
```
make run
```

2. The program will probe expansion RAM blocks and display the total installed RAM on the screen (e.g., "Total RAM: 5KB" for unexpanded systems).

For testing with actual hardware, you will need to burn the `vic20_memmap.bin`
file onto a cartridge EPROM or use a cartridge loader such as the 
Penultimate Cartridge.

## Screenshots

![Screenshot with 5KB of configured RAM](vice-screenshot-5KB.png)

![Screenshot with 32KB of configured RAM](vice-screenshot-32KB.png)
