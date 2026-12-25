// isa.vh - shared definitions for ENCS4370 Project 2 (owner: Jibreel)
// Opcodes are taken from Section 4 of the project specification.
`ifndef ISA_VH
`define ISA_VH

// ---------------- R-type:  opcode[15:11] Rd[10:8] Rs[7:5] Rt[4:2] 00 ----------------
`define OP_ADD   5'd13
`define OP_SUB   5'd6
`define OP_AND   5'd19
`define OP_OR    5'd24
`define OP_XOR   5'd2
`define OP_NOR   5'd28
`define OP_SLL   5'd9
`define OP_SRL   5'd22
`define OP_CLR   5'd15
`define OP_JR    5'd30
`define OP_MOVZ  5'd4

// ---------------- I-type:  opcode[15:11] Rt[10:8] Rs[7:5] Imm5[4:0] -----------------
`define OP_ADDI  5'd17
`define OP_ANDI  5'd8
`define OP_ORI   5'd26
`define OP_LW    5'd11
`define OP_LB    5'd21
`define OP_SW    5'd3
`define OP_SWAP  5'd27
`define OP_BEQ   5'd12
`define OP_BNE   5'd31

// ---------------- J-type:  opcode[15:11] Offset11[10:0] -----------------------------
`define OP_J     5'd25
`define OP_JAL   5'd1

// ---------------- ALU operation codes (ALUOp) ---------------------------------------
`define ALU_ADD  3'b000
`define ALU_SUB  3'b001
`define ALU_AND  3'b010
`define ALU_OR   3'b011
`define ALU_XOR  3'b100
`define ALU_NOR  3'b101
`define ALU_SLL  3'b110
`define ALU_SRL  3'b111

`endif
