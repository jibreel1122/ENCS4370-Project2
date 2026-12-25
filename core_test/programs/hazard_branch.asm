# Wrongly fetched instructions after BEQ, BNE and JR must have no effect.
# R6 and mem[9] must stay 0. The testbench preloads mem[10] = 18.
# Expected: 1 stall (instruction 16), 4 times 2 cancelled instructions.
        ADDI R1, R0, 1          #  0  0001
        ADDI R2, R0, 1          #  1  0001
        BEQ  R1, R2, t1         #  2  taken, both operands forwarded
        SW   R1, 9(R0)          #  3  cancelled: no memory write
        ADDI R6, R6, 1          #  4  cancelled
t1:     ADDI R1, R1, 1          #  5  0002
        BNE  R1, R2, t2         #  6  taken
        JAL  bad                #  7  cancelled in ID: no jump, R7 not written
        ADDI R6, R6, 1          #  8  cancelled
t2:     BEQ  R1, R2, bad        #  9  not taken: no cycle is lost
        ADDI R3, R0, 3          # 10  0003
        ADDI R4, R0, 15         # 11  000F
        JR   R4                 # 12  target from EX
        SWAP R1, 9(R0)          # 13  cancelled
        ADDI R6, R6, 1          # 14  cancelled
        LW   R5, 10(R0)         # 15  0012 = 18
        JR   R5                 # 16  STALL, then jump to 18
        ADDI R6, R6, 1          # 17  cancelled
        J    0                  # 18
bad:    ADDI R6, R6, 1          # 19
        J    0                  # 20
