# RAW hazards solved by forwarding only. Expected: 0 stalls.
        ADDI R1, R0, 5          #  0
        ADD  R2, R1, R1         #  1  000A  Rs, Rt from EX   (distance 1)
        ADD  R3, R1, R2         #  2  000F  Rs from MEM (distance 2), Rt from EX
        ADD  R4, R1, R2         #  3  000F  Rs from WB  (distance 3), Rt from MEM
        ADD  R5, R1, R3         #  4  0014  Rs from the register file (distance 4), Rt from MEM
        ADDI R1, R0, 1          #  5  0001
        ADDI R1, R1, 2          #  6  0003  from EX
        ADDI R1, R1, 3          #  7  0006  EX and MEM both match: the newest value (EX) wins
        SUB  R6, R1, R5         #  8  FFF2  6 - 20
        ADDI R0, R0, 7          #  9  R0 is not written
        ADD  R5, R0, R0         # 10  0000  a write to R0 is never forwarded
        ADDI R2, R0, 12         # 11  000C
        SW   R2, 3(R0)          # 12  mem[3] = 000C, store data from EX
        SW   R2, 1(R2)          # 13  mem[13] = 000C, base and store data from MEM
        J    0                  # 14
