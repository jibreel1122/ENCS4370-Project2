# A MOVZ whose condition is false must not forward its result. Expected: 0 stalls.
        ADDI R1, R0, 7          #  0  0007
        ADDI R2, R0, 9          #  1  0009
        MOVZ R2, R1, R0         #  2  0007  condition true
        ADD  R3, R2, R0         #  3  0007  forwarded from MOVZ in EX
        ADDI R2, R0, 9          #  4  0009
        MOVZ R2, R1, R1         #  5  R2 stays 0009, condition false
        ADD  R4, R2, R0         #  6  0009  from ADDI in MEM, not from the cancelled MOVZ in EX
        ADD  R5, R2, R0         #  7  0009  from ADDI in WB
        ADDI R6, R0, 0          #  8  0000
        MOVZ R5, R1, R6         #  9  0007  the condition itself is forwarded
        J    0                  # 10
