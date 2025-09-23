    .text
    .globl _start

_start:
    li x1, 5           # x1 = 5
    li x2, 10          # x2 = 10
    add x3, x1, x2     # x3 = 15
    sub x4, x3, x1     # x4 = 10 (RAW hazard on x3)
    mul x5, x4, x1     # x5 = 50 (RAW hazard on x4)

    # ---- Compressed C Extension Instructions ----
    # C.ADDI: Add immediate (compressed)
    c.addi x6, 2       # x6 = x6 + 2 (compressed add immediate)

    # C.LI: Load immediate (compressed)
    c.li x7, 7         # x7 = 7 (compressed li)

    # C.MV: Move (compressed)
    c.mv x8, x1        # x8 = x1 (compressed mv)

    # C.ADD: Add (compressed)
    c.add x9, x8       # x9 = x9 + x8 (compressed add; usually x9 initialized first)

    # C.SUB: Subtract (compressed, RV32C in some implementations)
    c.sub x10, x1      # x10 = x10 - x1 (compressed sub; typically x10 pre-initialized)

    li x6, 0           # x6 = loop counter
    li x7, 3           # x7 = loop limit
loop:
    addi x6, x6, 1     # x6++
    beq x6, x7, exit   # branch taken on 3rd iteration
    jal x0, loop       # jump back to loop (flush test)

exit:
    li x8, 100         # x8 = 100
    add x9, x8, x1     # x9 = 105
    sub x10, x9, x2    # x10 = 95

    # ---- Additional C Extension Examples ----
    # C.J: Unconditional jump (compressed)
    c.j exit           # jump to exit (compressed jump)

    # C.BEQZ: Branch if equal to zero (compressed)
    c.beqz x6, exit    # branch to exit if x6 == 0

    # C.SW: Store word (compressed)
    # Example: Store x10 at address in x8 (offset 0)
    c.sw x10, 0(x8)    # MEM[x8+0] = x10 (compressed store word)
