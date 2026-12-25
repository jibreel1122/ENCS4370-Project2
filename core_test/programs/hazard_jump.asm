# J and JAL cancel one instruction; JR cancels two. R6 must stay 0.
        J    a                  #  0
        ADDI R6, R6, 1          #  1  cancelled
a:      JAL  sub                #  2  R7 = 3
        ADDI R1, R1, 1          #  3  0001  runs once, after the return
        J    end                #  4
sub:    JR   R7                 #  5  return address forwarded from MEM
        ADDI R6, R6, 1          #  6  cancelled
end:    ADD  R2, R7, R7         #  7  0006
        J    0                  #  8
