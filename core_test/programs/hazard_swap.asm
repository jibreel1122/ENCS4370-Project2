# SWAP reads and writes both the register and the memory word.
# The testbench preloads mem[3]=AAAA mem[4]=BBBB mem[C]=CCCC. Expected: 2 stalls (instructions 2 and 8).
        ADDI R1, R0, 1          #  0  0001
        SWAP R1, 3(R0)          #  1  R1 = AAAA, mem[3] = 0001 (store data from EX)
        SWAP R1, 4(R0)          #  2  STALL, R1 = BBBB, mem[4] = AAAA
        LW   R2, 4(R0)          #  3  AAAA  the word written by SWAP one cycle earlier
        SW   R1, 5(R0)          #  4  mem[5] = BBBB
        LW   R3, 5(R0)          #  5  BBBB
        ADDI R4, R0, 10         #  6  000A
        SWAP R4, 2(R4)          #  7  R4 = CCCC, mem[C] = 000A (address uses the old R4)
        ADD  R5, R4, R0         #  8  CCCC  STALL
        J    0                  #  9
