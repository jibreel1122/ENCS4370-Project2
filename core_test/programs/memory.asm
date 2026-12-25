# LW, LB, SW, SWAP. The testbench preloads:
#   mem[0]=1111  mem[4]=1280  mem[16]=FF7F  mem[31]=2222  mem[FFFF]=3333
        ADDI R1, R0, 15
        ADDI R1, R1, 1          # R1 = 16 (base)
        LW   R2, 0(R1)          # FF7F
        LW   R3, 15(R1)         # 2222  (mem[31], largest offset)
        LW   R4, -16(R1)        # 1111  (mem[0], smallest offset)
        LW   R4, -1(R0)         # 3333  (address FFFF)
        LB   R5, 0(R1)          # 007F  (low byte 7F is positive)
        LB   R5, 4(R0)          # FF80  (low byte 80 is negative)
        SW   R3, 1(R1)          # mem[17] = 2222
        SW   R4, -2(R1)         # mem[14] = 3333
        LW   R6, 1(R1)          # 2222
        SWAP R6, 0(R1)          # R6 = FF7F, mem[16] = 2222
        LW   R2, 0(R1)          # 2222
        SWAP R1, 1(R1)          # Rt = Rs: R1 = 2222, mem[17] = 0010
        LW   R3, 2(R0)          # 0000  (never written)
        ADDI R3, R0, 14
        SWAP R0, 0(R3)          # mem[14] = 0000, R0 stays 0
        LW   R0, 4(R0)          # R0 stays 0
        LW   R3, 3(R3)          # Rt = Rs: address 17, R3 = 0010
        J    0
