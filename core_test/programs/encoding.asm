# The five encoding examples of Section 4.4, given as raw words. mem[10] = 5A5A
        ADDI R1, R0, 5          #  0
        ADDI R2, R0, 7          #  1
        ADDI R4, R0, 2          #  2
        ADDI R4, R4, -1         #  3
        .word 0x6B28            #  4  ADD  R3, R1, R2   -> 000C
        .word 0x5E43            #  5  LW   R6, 3(R2)    -> mem[10]
        .word 0xFC1D            #  6  BNE  R4, R0, -3   -> 3 (taken once, then not taken)
        .word 0x8D1C            #  7  ADDI R5, R0, -4   -> FFFC
        .word 0x080C            #  8  JAL  +12          -> 20, R7 = 9
        ADDI R1, R0, 0          #  9  skipped
        ADDI R1, R0, 0          # 10  skipped
        ADDI R1, R0, 0          # 11  skipped
        ADDI R1, R0, 0          # 12  skipped
        ADDI R1, R0, 0          # 13  skipped
        ADDI R1, R0, 0          # 14  skipped
        ADDI R1, R0, 0          # 15  skipped
        ADDI R1, R0, 0          # 16  skipped
        ADDI R1, R0, 0          # 17  skipped
        ADDI R1, R0, 0          # 18  skipped
        ADDI R1, R0, 0          # 19  skipped
        J    0                  # 20
