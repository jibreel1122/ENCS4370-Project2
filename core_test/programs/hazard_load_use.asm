# Load-use hazards. The testbench preloads mem[3]=0012 mem[4]=0080 mem[6]=0002.
# Expected: 5 stalls (instructions 1, 6, 8, 10 and 11).
        LW   R1, 3(R0)          #  0  0012
        ADD  R2, R1, R1         #  1  0024  STALL
        LW   R3, 3(R0)          #  2  0012
        ADDI R4, R0, 1          #  3  0001  independent instruction fills the slot
        ADD  R5, R3, R4         #  4  0013  no stall: R3 from MEM
        LB   R6, 4(R0)          #  5  FF80
        SW   R6, 5(R0)          #  6  STALL (store data), mem[5] = FF80
        SWAP R2, 3(R0)          #  7  R2 = 0012, mem[3] = 0024
        ADD  R7, R0, R2         #  8  0012  STALL
        LW   R1, 6(R0)          #  9  0002
        LW   R1, 1(R1)          # 10  0024  STALL (base register), reads mem[3]
        BEQ  R1, R0, bad        # 11  STALL (branch operand), not taken
        LW   R2, 3(R0)          # 12  0024
        ADDI R4, R0, 8          # 13  0008  no stall: bits [4:2] = 2 are part of the immediate
        LW   R0, 3(R0)          # 14  R0 is not written
        ADD  R3, R0, R0         # 15  0000  no stall for R0
        J    0                  # 16
bad:    ADDI R3, R0, -1         # 17
        J    0                  # 18
