# All R-type instructions except JR, shift limits, both MOVZ outcomes, writes to R0
        ADDI R1, R0, 12         # R1 = 000C
        ADDI R2, R0, 10         # R2 = 000A
        ADD  R3, R1, R2         # 0016
        SUB  R3, R1, R2         # 0002
        SUB  R3, R2, R1         # FFFE  (negative result)
        AND  R3, R1, R2         # 0008
        OR   R3, R1, R2         # 000E
        XOR  R3, R1, R2         # 0006
        NOR  R3, R1, R2         # FFF1
        ADDI R4, R0, -1         # R4 = FFFF
        ADDI R5, R0, 15
        SLL  R3, R4, R5         # 8000  (shift by 15)
        ADD  R3, R3, R3         # 0000  (carry out is dropped)
        SRL  R3, R4, R5         # 0001  (logical: zeros enter)
        ADDI R5, R5, 1          # R5 = 0010, low 4 bits are 0
        SLL  R3, R4, R5         # FFFF  (shift by 0)
        ADDI R5, R5, 3          # R5 = 0013, low 4 bits are 3
        SLL  R3, R4, R5         # FFF8
        SRL  R3, R4, R5         # 1FFF
        CLR  R3                 # 0000
        MOVZ R3, R1, R0         # condition true:  R3 = 000C
        MOVZ R3, R2, R1         # condition false: R3 stays 000C
        MOVZ R5, R1, R5         # condition false, Rd = Rt: R5 stays 0013
        MOVZ R0, R1, R0         # condition true, but R0 stays 0
        ADD  R0, R1, R2         # R0 stays 0
        ADDI R0, R0, 7          # R0 stays 0
        ADD  R6, R0, R0         # 0000
        J    0
