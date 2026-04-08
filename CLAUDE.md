# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a RISC-V RV32IMC pipelined CPU implementation in Verilog. It supports the full RV32I base instruction set, the M extension (multiplication/division), and the C extension (16-bit compressed instructions).

## Build and Simulation Commands

```bash
# Build and simulate (from rtl/ directory)
cd rtl
make all           # Assembles instr.S → instr.hex, compiles Verilog → rv32im.vvp
vvp rv32im.vvp     # Run simulation

# Clean build artifacts
make clean

# Individual steps
riscv32-unknown-elf-as -o instr.elf instr.S         # Assemble
riscv32-unknown-elf-objcopy -O binary instr.elf instr.bin  # Extract binary
iverilog -o rv32im.vvp *.v                          # Compile Verilog
```

To test different programs, modify `rtl/instr.S` or place assembly files there. Sample tests are in `assembly-tests/` organized into `basic/`, `hazards/`, and `integration/` directories.

## Prerequisites

- Icarus Verilog (`iverilog`, `vvp`)
- RISC-V GNU toolchain: `riscv32-unknown-elf-as`, `riscv32-unknown-elf-objcopy`

## Architecture

### 5-Stage Pipeline

| Stage | Module | Purpose |
|-------|--------|---------|
| IF | `if_stage.v` | Instruction fetch with PC management, branch prediction integration |
| ID | `id_stage.v` | Decode, register file read, control signal generation |
| EX | `ex_stage.v` | ALU operations, branch evaluation, MUL/DIV |
| MEM | `data_mem.v` | Load/store operations |
| WB | (in `core.v`) | Write result to register file |

### Key Modules

- **`core.v`**: Top-level module connecting all stages, contains pipeline registers (IF/ID, ID/EX, EX/MEM, MEM/WB)
- **`c_decoder.v`**: Expands 16-bit compressed instructions to 32-bit equivalents before ID stage
- **`forwarding_unit.v`**: Data hazard resolution - forwards results from MEM/WB to EX stage
- **`hdu.v`**: Hazard detection unit - stalls pipeline on load-use hazards
- **`branch_predictor.v`**: 2-bit saturating counter BHT (256 entries) for branch prediction
- **`btb.v`**: Branch Target Buffer (256 entries) caching branch targets

### Hazard Handling

1. **Data forwarding** (`forwarding_unit.v`):
   - Forward from EX/MEM pipeline register (forwardA/B = 10)
   - Forward from MEM/WB stage (forwardA/B = 01)
   - Uses register values from EX stage (forwardA/B = 00)

2. **Pipeline stalling** (`hdu.v`):
   - Stalls when EX stage has load instruction and destination matches ID stage source registers
   - Inserts NOP bubble into ID/EX pipeline register

3. **Pipeline flushing**:
   - Triggered on branch taken, jump, or JALR
   - IF/ID and ID/EX registers cleared to NOP

### Branch Prediction

- **BHT**: 256-entry 2-bit saturating counter, indexed by PC[9:2]
- **BTB**: 256-entry cache storing branch targets with 12-bit tags
- Prediction lookup in IF stage, update on branch resolution in EX stage
- Misprediction triggers pipeline flush and PC correction

### Instruction Memory

- 1KB instruction memory in `if_stage.v` (1024 x 32-bit words)
- 1KB data memory in `data_mem.v` (256 x 32-bit words)
- Hex file loaded via `$readmemh` - byte order swapped for RISC-V little-endian

## Testing

Sample assembly tests validate:
- `basic/alu_ops.S`: R-type arithmetic/logical operations
- `basic/branch_jump.S`: Control flow instructions
- `basic/load_store.S`: Memory operations
- `basic/imm_ops.S`: Immediate arithmetic
- `hazards/`: Data hazard and forwarding scenarios
- `integration/`: Combined instruction tests

Waveform inspection via `$display` statements in `core.v` logs each cycle's pipeline state.