# ADDI sign-extends; ANDI and ORI zero-extend
        ADDI R1, R0, 15         # 000F  (largest)
        ADDI R1, R0, -16        # FFF0  (smallest)
        ADDI R1, R1, 15         # FFFF
        ANDI R2, R1, 31         # 001F  (FFFF if sign-extended)
        ANDI R2, R1, 16         # 0010  (FFF0 if sign-extended)
        ORI  R3, R0, 31         # 001F  (FFFF if sign-extended)
        ORI  R3, R0, 16         # 0010  (FFF0 if sign-extended)
        ORI  R3, R3, 5          # 0015
        ADDI R1, R1, 1          # 0000  (wraps)
        J    0
