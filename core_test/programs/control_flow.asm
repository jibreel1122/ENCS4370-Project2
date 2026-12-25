# Branches (both outcomes, both directions), J, JAL, JR.
# R6 collects a mark for every instruction that must NOT run, so it has to stay 0.
        ADDI R1, R0, 3          #  0
        ADDI R2, R0, 3          #  1
        BEQ  R1, R2, eq_ok      #  2  taken, forward
        ADDI R6, R6, 1          #  3  skipped
eq_ok:  BNE  R1, R2, bad        #  4  not taken
        BEQ  R1, R0, bad        #  5  not taken
loop:   ADDI R3, R3, 2          #  6  runs 3 times: R3 = 6
        ADDI R1, R1, -1         #  7
        BNE  R1, R0, loop       #  8  taken twice (backward), then not taken
        J    over               #  9  forward
bad:    ADDI R6, R6, 1          # 10  skipped
sub:    ADDI R4, R4, 5          # 11  subroutine: R4 = R4 + 5
        JR   R7                 # 12  return
over:   JAL  sub                # 13  backward call, R7 = 14
        JAL  sub                # 14  second call,   R7 = 15
        ADDI R5, R0, 1          # 15
        J    0                  # 16
