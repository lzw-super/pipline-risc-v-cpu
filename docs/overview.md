# Pipeline Architecture

The CPU consists of the following stages, encapsulated in a modular Verilog unit (`core.v`) with dedicated pipeline registers. The design now integrates **branch prediction** to improve performance by reducing control hazard penalties.

### 1. Instruction Fetch (IF)
- Fetches instruction from instruction memory using the current Program Counter (PC)
- **Branch Prediction Logic**:
  - Utilizes a simple branch predictor (2-bit saturating counter) to speculate the next PC for branch instructions
  - Fetches the predicted target instruction to minimize stalls due to branches
- Handles PC updates for sequential execution, branch/jump targets, and predicted branches
- Outputs instruction and updated/predicted PC to the next stage

### 2. Instruction Decode (ID)
- Decodes instruction fields (opcode, funct3, funct7, rs1, rs2, rd)
- Reads source operands from the register file
- Generates control signals for execution, memory access, and write-back
- Prepares immediate values and passes control/data to EX stage
- Identifies branch instructions and assists with branch history updates

### 3. Execute (EX)
- Performs ALU operations (arithmetic, logical, comparisons)
- Computes branch/jump targets and evaluates branch conditions
- Handles multiplication/division for RV32M instructions
- **Branch Resolution**:
  - Confirms branch prediction outcome
  - If mispredicted, triggers pipeline flush and corrects PC
- Outputs ALU result, branch decision, and memory address to MEM stage

### 4. Memory Access (MEM)
- Performs load/store operations with data memory
- Applies byte/halfword/word alignment and sign-extension as needed
- Forwards ALU result or loaded data to WB stage

### 5. Write Back (WB)
- Writes result back to the destination register (`rd`)
- Selects between ALU result and memory data based on instruction type
- Ensures correct register file update and architectural state consistency

## Key Features

- Modular stage-wise design with clean interfaces
- **Integrated branch prediction** for improved control hazard handling
  - Fast speculative fetch and recovery on misprediction
  - Pipeline flush logic to handle mispredictions
- Branch and jump logic with flush and control hazard mitigation
- Minimal test programs for instruction-level and hazard-level validation
- Waveform-level verification of architectural invariants
- Designed for extensibility and future architectural enhancements

## Validation Strategy

- **Waveform Inspection**: Register file updates, PC alignment, memory access correctness, branch prediction accuracy, misprediction recovery
- **Minimal Assembly Tests**: Fibonacci sequence, memory stress tests, control flow probes, branch-heavy programs to test prediction
- **Regression Suite**: Covers arithmetic, memory, and control instructions under pipeline conditions, including branch prediction cases

## Integration Notes

- Designed to be integrated into a larger SoC or simulation environment
- Compatible with standard Verilog simulation tools
- Interfaces exposed for instruction memory, data memory, and external control
- **Branch predictor module interface** provided for extensibility and testing
