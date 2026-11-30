    .globl _start
_start:
    addi x1, x0, 5
    addi x2, x0, 7
    add  x3, x1, x2
    sw   x3, 0(x0)
    lw   x4, 0(x0)
    beq  x3, x4, done
    addi x5, x0, 1
done:
    jal  x0, done