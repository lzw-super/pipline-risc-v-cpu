# Supported Instructions — RV32IMC Pipelined CPU Core

This document outlines the instruction set implemented and validated in the RV32IMC pipelined CPU core. The design supports the full RV32I base instruction set, the RV32M extension for integer multiplication and division, and the RV32C compressed instruction extension.

## RV32I Base Instruction Set

### Arithmetic & Logical Instructions
| Mnemonic | Description                     | Format  |
|----------|----------------------------------|---------|
| ADD      | Add                             | R-type  |
| SUB      | Subtract                        | R-type  |
| AND      | Bitwise AND                     | R-type  |
| OR       | Bitwise OR                      | R-type  |
| XOR      | Bitwise XOR                     | R-type  |
| SLL      | Shift Left Logical              | R-type  |
| SRL      | Shift Right Logical             | R-type  |
| SRA      | Shift Right Arithmetic          | R-type  |
| SLT      | Set Less Than                   | R-type  |
| SLTU     | Set Less Than Unsigned          | R-type  |

### Immediate Instructions
| Mnemonic | Description                     | Format  |
|----------|----------------------------------|---------|
| ADDI     | Add Immediate                   | I-type  |
| ANDI     | AND Immediate                   | I-type  |
| ORI      | OR Immediate                    | I-type  |
| XORI     | XOR Immediate                   | I-type  |
| SLLI     | Shift Left Logical Immediate    | I-type  |
| SRLI     | Shift Right Logical Immediate   | I-type  |
| SRAI     | Shift Right Arithmetic Immediate| I-type  |
| SLTI     | Set Less Than Immediate         | I-type  |
| LUI      | Load Upper Immediate            | U-type  |
| AUIPC    | Add Upper Immediate to PC       | U-type  |

### Load Instructions
| Mnemonic | Description                     | Format  |
|----------|----------------------------------|---------|
| LW       | Load Word                       | I-type  |

### Store Instructions
| Mnemonic | Description                     | Format  |
|----------|----------------------------------|---------|
| SW       | Store Word                      | S-type  |

### Control Flow Instructions
| Mnemonic | Description                          | Format  |
|----------|--------------------------------------|---------|
| BEQ      | Branch if Equal                      | B-type  |
| BNE      | Branch if Not Equal                  | B-type  |
| BLT      | Branch if Less Than                  | B-type  |
| BGE      | Branch if Greater or Equal           | B-type  |
| BLTU     | Branch if Less Than (Unsigned)       | B-type  |
| BGEU     | Branch if Greater or Equal (Unsigned)| B-type  |
| JAL      | Jump and Link                        | J-type  |
| JALR     | Jump and Link Register               | I-type  |


## RV32M Extension (Multiplication & Division)

| Mnemonic | Description                     | Format  |
|----------|----------------------------------|---------|
| MUL      | Multiply                        | R-type  |
| DIV      | Divide Signed                   | R-type  |
| DIVU     | Divide Unsigned                 | R-type  |
| REM      | Remainder Signed                | R-type  |
| REMU     | Remainder Unsigned              | R-type  |


## RV32C Extension (Compressed Instructions)

The RV32C extension implements 16-bit compressed instructions for improved code density and performance. All major instruction categories are supported in compressed form.

### Supported Compressed Instructions

| Mnemonic   | Description                         | Equivalent RV32I Instruction   |
|------------|-------------------------------------|-------------------------------|
| C.ADDI     | Compressed Add Immediate            | ADDI                          |
| C.LI       | Compressed Load Immediate           | ADDI (rd, x0, imm)            |
| C.LUI      | Compressed Load Upper Immediate     | LUI                           |
| C.SRLI     | Compressed Shift Right Logical      | SRLI                          |
| C.SRAI     | Compressed Shift Right Arithmetic   | SRAI                          |
| C.ANDI     | Compressed AND Immediate            | ANDI                          |
| C.SUB      | Compressed Subtract                 | SUB                           |
| C.XOR      | Compressed XOR                     | XOR                           |
| C.OR       | Compressed OR                      | OR                            |
| C.AND      | Compressed AND                     | AND                           |
| C.ADD      | Compressed Add                     | ADD                           |
| C.MV       | Compressed Move                    | ADD (rd, rs2, x0)             |
| C.J        | Compressed Jump                    | JAL (x0, offset)              |
| C.JAL      | Compressed Jump and Link           | JAL (x1, offset)              |
| C.JR       | Compressed Jump Register           | JALR (x0, rs1, 0)             |
| C.JALR     | Compressed Jump and Link Register  | JALR (x1, rs1, 0)             |
| C.BEQZ     | Compressed Branch if Equal to Zero | BEQ                           |
| C.BNEZ     | Compressed Branch if Not Equal Zero| BNE                           |
| C.LW       | Compressed Load Word               | LW                            |
| C.SW       | Compressed Store Word              | SW                            |
| C.LWSP     | Compressed Load Word from SP       | LW                            |
| C.SWSP     | Compressed Store Word to SP        | SW                            |
| C.NOP      | Compressed No Operation            | ADDI (x0, x0, 0)              |
| C.EBREAK   | Compressed Break                   | EBREAK                        |

> **Note:** Only instructions compliant with RV32C (no floating-point or system/CSR ops) are listed. Unimplemented compressed instructions will trap or be treated as illegal.

## Validation Status

All instructions listed above have been:
- Simulated using minimal assembly programs
- Verified via waveform inspection
- Included in regression suites for control/data hazard scenarios
- Compressed instructions have been tested for interoperability with standard and compressed code streams

## Notes

- Instructions are decoded and executed with full pipeline support, including flush and hazard mitigation.
- Memory alignment and sign-extension are handled per RISC-V specification.
- Compressed instructions are expanded and executed in the pipeline transparently.
- AUIPC and LUI are validated with operand muxing and PC-relative addressing logic.
- Future extensions may include CSR instructions, floating-point operations, and interrupt handling.

---
