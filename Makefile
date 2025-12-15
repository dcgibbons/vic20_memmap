# --- Project Configuration ---
PROJECT  = vic20_memmap
SRC      = $(PROJECT).s
BIN      = $(PROJECT).bin
CRT      = $(PROJECT).crt
MAP      = $(PROJECT).map

# --- Paths ---
INC_DIR  = ./
CFG_FILE = ./vic20-cart.cfg

# --- Tools ---
CL65     = cl65
CARTCONV = cartconv
EMULATOR = xvic

# --- Addresses ---
# $A000 is Block 5 (Standard 8K Cartridge Area)
START_ADDR = 0xA000

# --- Flags ---
# CL65 Flags:
# -t none:      No system header (Raw binary)
# --start-addr: Set the origin to $A000
# -Wa -I...:    Pass include path to assembler
# -m:           Generate map file
CLFLAGS  = -t vic20 -C $(CFG_FILE) --start-addr $(START_ADDR) -Wa -I,$(INC_DIR) -m $(MAP)

# Cartconv Flags:
# -t vic20: Target machine
# -l:       Load address (Required for raw .bin input)
CCFLAGS  = -t vic20 -l $(START_ADDR)

# Emulator Flags:
# -cartA: Attach file as 8K Block 5 Cartridge
# -memory none: Ensure unexpanded baseline
EMUFLAGS = -memory none -cartcrt

# --- Targets ---

.PHONY: all clean run

all: $(CRT)

# 1. Assemble & Link to Raw Binary (.bin)
$(BIN): $(SRC)
	$(CL65) $(CLFLAGS) -o $@ $<

# 2. Convert Binary to VICE Cartridge (.crt)
$(CRT): $(BIN)
	$(CARTCONV) $(CCFLAGS) -i $< -o $@

# 3. Run
run: $(CRT)
	$(EMULATOR) $(EMUFLAGS) $(CRT)

clean:
	rm -f $(BIN) $(CRT) $(MAP) *.o
