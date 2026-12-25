# The ten opcodes the specification does not define must change nothing.
        ADDI R1, R0, 9
        .word 0x0124            # opcode 0
        .word 0x2924            # opcode 5
        .word 0x3924            # opcode 7
        .word 0x5124            # opcode 10
        .word 0x7124            # opcode 14
        .word 0x8124            # opcode 16
        .word 0x9124            # opcode 18
        .word 0xA124            # opcode 20
        .word 0xB924            # opcode 23
        .word 0xE924            # opcode 29
        ADDI R2, R1, 1          # 000A
        J    0
