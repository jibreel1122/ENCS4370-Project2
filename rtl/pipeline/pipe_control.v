// pipe_control.v - main control of the pipelined processor (owner: Jibreel)
// Combinational: decodes the opcode of the instruction in ID. The signals of the later
// stages travel with the instruction in the pipeline registers.
// An unused opcode (and a bubble, opcode 0) sets every write and jump signal to 0.
`include "isa.vh"

module pipe_control (
    input      [4:0] Opcode,

    // used in ID
    output           RBSrc,      // second register read: 0: Inst[4:2]   1: Inst[10:8]
    output           RegDst,     // register written:     0: Inst[10:8]  1: R7
    output     [1:0] ExtOp,      // immediate: 0: zero_ext(Imm5)  1: sign_ext(Imm5)  2: sign_ext(Off11)
    output           Jump,       // J or JAL
    output           UsesRs,     // the instruction reads Rs
    output           UsesRt,     // the instruction reads Rt

    // used in EX
    output           ALUSrc,     // ALU operand B: 0: B   1: immediate
    output reg [2:0] ALUOp,      // ALU operation (isa.vh)
    output           Link,       // JAL: the result is PC + 1
    output           Beq, Bne, Jr, Movz,

    // used in MEM
    output           MemRead,    // LW, LB, SWAP (needed to detect the load-use hazard)
    output           MemWrite,   // SW, SWAP
    output     [1:0] MemtoReg,   // write-back data: 0: ALU result  1: memory word  2: sign_ext(low byte)

    // used in WB
    output           RegWrite
);
    wire LW   = (Opcode == `OP_LW),    LB   = (Opcode == `OP_LB);
    wire SW   = (Opcode == `OP_SW),    SWAP = (Opcode == `OP_SWAP);
    wire ANDI = (Opcode == `OP_ANDI),  ORI  = (Opcode == `OP_ORI);

    wire RType  = (Opcode == `OP_ADD) || (Opcode == `OP_SUB) || (Opcode == `OP_AND) ||
                  (Opcode == `OP_OR)  || (Opcode == `OP_XOR) || (Opcode == `OP_NOR) ||
                  (Opcode == `OP_SLL) || (Opcode == `OP_SRL) || (Opcode == `OP_CLR) || Movz;
    wire IType  = (Opcode == `OP_ADDI) || ANDI || ORI;
    wire Branch = Beq || Bne;

    assign Beq  = (Opcode == `OP_BEQ);
    assign Bne  = (Opcode == `OP_BNE);
    assign Jr   = (Opcode == `OP_JR);
    assign Movz = (Opcode == `OP_MOVZ);
    assign Link = (Opcode == `OP_JAL);
    assign Jump = (Opcode == `OP_J) || Link;

    assign MemRead  = LW || LB || SWAP;
    assign MemWrite = SW || SWAP;
    assign RegWrite = RType || IType || MemRead || Link;   // MOVZ may cancel it in EX

    assign RBSrc    = MemWrite || Branch;
    assign RegDst   = Link;
    assign UsesRs   = RType || IType || MemRead || MemWrite || Branch || Jr;
    assign UsesRt   = RType || MemWrite || Branch;
    assign ALUSrc   = IType || MemRead || MemWrite;

    assign ExtOp    = Jump ? 2'd2 : (ANDI || ORI) ? 2'd0 : 2'd1;
    assign MemtoReg = LB   ? 2'd2 : (LW || SWAP)  ? 2'd1 : 2'd0;

    always @(*)
        case (Opcode)
            `OP_SUB, `OP_BEQ, `OP_BNE:  ALUOp = `ALU_SUB;
            `OP_AND, `OP_ANDI, `OP_CLR: ALUOp = `ALU_AND;   // CLR: R0 & R0 = 0
            `OP_OR,  `OP_ORI:           ALUOp = `ALU_OR;
            `OP_XOR:                    ALUOp = `ALU_XOR;
            `OP_NOR:                    ALUOp = `ALU_NOR;
            `OP_SLL:                    ALUOp = `ALU_SLL;
            `OP_SRL:                    ALUOp = `ALU_SRL;
            default:                    ALUOp = `ALU_ADD;   // ADD, ADDI, addresses, MOVZ (A + 0)
        endcase
endmodule
