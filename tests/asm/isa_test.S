.globl _start
_start:
    # Results: 0x80010400 (DMEM base + 256 words).
    lui x31, 0x80010
    addi x31, x31, 0x400

    # R-type arithmetic & logic 
    addi x1, x0, 12
    addi x2, x0, 10
    
    add  x3, x1, x2     # x3 = 22
    sw   x3, 0(x31)
    
    sub  x3, x1, x2     # x3 = 2
    sw   x3, 4(x31)
    
    and  x3, x1, x2     # x3 = 8
    sw   x3, 8(x31)
    
    or   x3, x1, x2     # x3 = 14
    sw   x3, 12(x31)
    
    xor  x3, x1, x2     # x3 = 6
    sw   x3, 16(x31)

    # Shifts and Comparisons 
    addi x1, x0, -16    # x1 = 0xFFFFFFF0
    addi x2, x0, 2
    
    sll  x3, x1, x2     # x3 = -64 (0xFFFFFFC0)
    sw   x3, 20(x31)
    
    srl  x3, x1, x2     # x3 = 0x3FFFFFFC
    sw   x3, 24(x31)
    
    sra  x3, x1, x2     # x3 = -4 (0xFFFFFFFC)
    sw   x3, 28(x31)
    
    slt  x3, x1, x2     # x3 = 1 (-16 < 2)
    sw   x3, 32(x31)
    
    sltu x3, x1, x2     # x3 = 0 (0xFFFFFFF0 > 2)
    sw   x3, 36(x31)

    # I-type immediate 
    addi x3, x0, -5     # x3 = -5
    sw   x3, 40(x31)
    
    andi x3, x1, 15     # x3 = 0 (0xF0 & 0x0F)
    sw   x3, 44(x31)
    
    ori  x3, x0, 0x7F0  # x3 = 2032
    sw   x3, 48(x31)
    
    xori x3, x1, -1     # x3 = 15 (0x0000000F)
    sw   x3, 52(x31)
    
    slti x3, x1, -10    # x3 = 1 (-16 < -10)
    sw   x3, 56(x31)

    # Byte and Half Loads/Stores 
    # Load a known pattern into x5
    lui x5, 0xABCDE
    addi x5, x5, 0x123  # x5 = 0xABCDE123
    
    sw   x5, 64(x31)    # mem[0x40] = 0xABCDE123
    lw   x6, 64(x31)    # x6 = 0xABCDE123
    
    lb   x3, 64(x31)    # x3 = 0x23 (unsigned)
    sw   x3, 68(x31)
    
    lb   x3, 67(x31)    # x3 = 0xFFFFFFAB (sign-extended)
    sw   x3, 72(x31)
    
    lbu  x3, 67(x31)    # x3 = 0x000000AB
    sw   x3, 76(x31)
    
    lh   x3, 66(x31)    # x3 = 0xFFFFABCD (sign-extended)
    sw   x3, 80(x31)
    
    lhu  x3, 66(x31)    # x3 = 0x0000ABCD
    sw   x3, 84(x31)

    # Branches 
    # (Values: x1=-16, x2=2)
    beq x1, x2, fail
    beq x1, x1, pass_beq
fail:
    addi x7, x0, 1
    sw   x7, 88(x31)
pass_beq:
    bne x1, x1, fail_bne
    bne x1, x2, pass_bne
fail_bne:
    addi x7, x0, 1
    sw   x7, 92(x31)
pass_bne:
    blt x1, x2, pass_blt
    addi x7, x0, 1
    sw   x7, 96(x31)
pass_blt:
    bge x2, x1, pass_bge
    addi x7, x0, 1
    sw   x7, 100(x31)
pass_bge:
    bltu x2, x1, pass_bltu
    addi x7, x0, 1
    sw   x7, 104(x31)
pass_bltu:
    bgeu x1, x2, pass_bgeu
    addi x7, x0, 1
    sw   x7, 108(x31)
pass_bgeu:

    # JAL / JALR 
    jal  x10, target
jal_link:
    addi x7, x0, 1      # skipped
    sw   x7, 112(x31)
target:
    sw   x10, 116(x31)  # Save return PC

    # Test JALR
    lui  x11, %hi(target_80)
    addi x11, x11, %lo(target_80+1) # Odd target exercises JALR bit-zero clearing.
    jalr x12, 0(x11)
jalr_link:
    
    addi x7, x0, 1      # skipped
    sw   x7, 120(x31)

.org 0x140
target_80:
    sw   x12, 124(x31)  # Save return PC

done:
    # Remaining computation categories and extreme immediate shifts.
    sltiu x3, x1, 2
    sw x3, 128(x31)
    addi x4, x0, 1
    sltiu x3, x4, -1
    sw x3, 132(x31)
    slli x3, x4, 31
    sw x3, 136(x31)
    srli x3, x1, 31
    sw x3, 140(x31)
    srai x3, x1, 31
    sw x3, 144(x31)
    slli x3, x1, 0
    sw x3, 148(x31)
    srli x3, x1, 0
    sw x3, 152(x31)
    srai x3, x1, 0
    sw x3, 156(x31)
    lui x3, 0x12345
    sw x3, 160(x31)
auipc_site:
    auipc x3, 0
    sw x3, 164(x31)
    # Masked writes preserve the other lanes.
    sw x5, 252(x31)
    addi x3, x0, 0x55
    sb x3, 253(x31)
    lw x3, 252(x31)
    sw x3, 168(x31)
    addi x3, x0, 0x678
    sh x3, 254(x31)
    lw x3, 252(x31)
    sw x3, 172(x31)
    sw x6, 176(x31)     # Original LW result must be checked too.
    addi x0, x0, 123
    sw x0, 180(x31)
    # All six not-taken branch conditions, with a positive completion signature.
    beq x1, x2, fail_extra
    bne x1, x1, fail_extra
    blt x2, x1, fail_extra
    bge x1, x2, fail_extra
    bltu x1, x2, fail_extra
    bgeu x2, x1, fail_extra
    addi x7, x0, 1
    sw x7, 184(x31)
    # All six taken conditions; missing any branch reaches the failure path.
    beq x1, x1, taken_bne
    jal x0, fail_extra
taken_bne:
    bne x1, x2, taken_blt
    jal x0, fail_extra
taken_blt:
    blt x1, x2, taken_bge
    jal x0, fail_extra
taken_bge:
    bge x2, x1, taken_bltu
    jal x0, fail_extra
taken_bltu:
    bltu x2, x1, taken_bgeu
    jal x0, fail_extra
taken_bgeu:
    bgeu x1, x2, branches_done
    jal x0, fail_extra
branches_done:
    sw x7, 188(x31)
    fence iorw, iorw
    addi x7, x0, 0x600
    sw x7, 192(x31)
    ecall
fail_extra:
    addi x7, x0, -1
    sw x7, 192(x31)
    ebreak
