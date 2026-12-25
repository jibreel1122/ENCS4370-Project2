// control.v - control unit of the multi-cycle processor (owner: Jibreel)
// A finite state machine: state register + next-state logic + output logic.
// Every control signal is 0 unless a state sets it.
`include "isa.vh"

module control (
    input            clk, reset,
    input      [4:0] Opcode,     // IR[15:11]
    input            Zero,       // ALU result is 0 (BRANCH: A == B)
    input            BZero,      // register B is 0 (MOVZ condition)

    output reg       PCWrite,    // PC <- next PC
    output reg [1:0] PCSource,   // 0: ALU result   1: ALUOut   2: A
    output reg       IRWrite,    // IR <- instruction memory
    output           RBSrc,      // second register read: 0: IR[4:2]   1: IR[10:8]
    output reg       RegDst,     // register written:     0: IR[10:8]  1: R7
    output reg       RegWrite,   // register file write enable
    output reg [1:0] MemtoReg,   // write-back data: 0: ALUOut  1: MDR  2: sign_ext(MDR[7:0])
    output reg       MemWrite,   // data memory write enable
    output reg       ALUSrcA,    // ALU operand A: 0: PC   1: A
    output reg [1:0] ALUSrcB,    // ALU operand B: 0: B    1: extended immediate   2: constant 1
    output reg [1:0] ExtOp,      // immediate: 0: zero_ext(Imm5)  1: sign_ext(Imm5)  2: sign_ext(Off11)
    output reg [2:0] ALUOp,      // ALU operation (isa.vh)
    output           InstrDone   // 1 in the last cycle of an instruction
);

    // ------------------------------- states -------------------------------
    localparam FETCH     = 4'd0,   // IR <- IMem[PC];  ALUOut <- PC + 1
               DECODE    = 4'd1,   // A, B <- registers;  PC <- PC + 1 or jump target;  ALUOut <- branch target
               ADDR      = 4'd2,   // ALUOut <- A + sign_ext(Imm5)
               MEM_READ  = 4'd3,   // MDR <- DMem[ALUOut]
               LOAD_WB   = 4'd4,   // Reg[Rt] <- MDR (LW) or sign_ext(MDR[7:0]) (LB)
               MEM_WRITE = 4'd5,   // DMem[ALUOut] <- B
               EXEC_R    = 4'd6,   // ALUOut <- A op B
               ALU_WB    = 4'd7,   // Reg[Rd or Rt] <- ALUOut
               BRANCH    = 4'd8,   // if taken: PC <- ALUOut
               EXEC_I    = 4'd9,   // ALUOut <- A op immediate
               SWAP_WB   = 4'd10,  // DMem[ALUOut] <- B;  Reg[Rt] <- MDR
               JR_PC     = 4'd11;  // PC <- A

    reg [3:0] state, next_state;

    always @(posedge clk)
        if (reset) state <= FETCH;
        else       state <= next_state;

    // -------------------------- next-state logic --------------------------
    always @(*) begin
        next_state = FETCH;
        case (state)
            FETCH:    next_state = DECODE;
            DECODE:
                case (Opcode)
                    `OP_LW, `OP_LB, `OP_SW, `OP_SWAP:    next_state = ADDR;
                    `OP_ADD, `OP_SUB, `OP_AND, `OP_OR,
                    `OP_XOR, `OP_NOR, `OP_SLL, `OP_SRL,
                    `OP_CLR, `OP_MOVZ:                   next_state = EXEC_R;
                    `OP_ADDI, `OP_ANDI, `OP_ORI:         next_state = EXEC_I;
                    `OP_BEQ, `OP_BNE:                    next_state = BRANCH;
                    `OP_JR:                              next_state = JR_PC;
                    default:                             next_state = FETCH;  // J, JAL, unused opcodes
                endcase
            ADDR:     next_state = (Opcode == `OP_SW)   ? MEM_WRITE : MEM_READ;
            MEM_READ: next_state = (Opcode == `OP_SWAP) ? SWAP_WB   : LOAD_WB;
            EXEC_R:   next_state = ALU_WB;
            EXEC_I:   next_state = ALU_WB;
            default:  next_state = FETCH;                // last state of each instruction
        endcase
    end

    assign InstrDone = (next_state == FETCH);

    // ---------------------------- output logic ----------------------------
    // Depends on the opcode only, so register B is re-read from the same place in every state.
    assign RBSrc = (Opcode == `OP_SW)  || (Opcode == `OP_SWAP) ||
                   (Opcode == `OP_BEQ) || (Opcode == `OP_BNE);

    always @(*) begin
        PCWrite  = 1'b0;   PCSource = 2'd0;   IRWrite = 1'b0;
        RegDst   = 1'b0;   RegWrite = 1'b0;   MemtoReg = 2'd0;
        MemWrite = 1'b0;
        ALUSrcA  = 1'b0;   ALUSrcB  = 2'd0;   ExtOp   = 2'd0;
        ALUOp    = `ALU_ADD;

        case (state)
            FETCH: begin
                IRWrite = 1'b1;
                ALUSrcB = 2'd2;                       // PC + 1
            end

            DECODE: begin                             // PC still holds this instruction's address
                ALUSrcB = 2'd1;                       // PC + offset
                PCWrite = 1'b1;
                if (Opcode == `OP_J || Opcode == `OP_JAL) begin
                    ExtOp    = 2'd2;
                    PCSource = 2'd0;                  // PC <- PC + sign_ext(Off11)
                end else begin
                    ExtOp    = 2'd1;
                    PCSource = 2'd1;                  // PC <- PC + 1 (from ALUOut)
                end
                if (Opcode == `OP_JAL) begin
                    RegDst   = 1'b1;
                    RegWrite = 1'b1;                  // R7 <- PC + 1 (from ALUOut)
                end
            end

            ADDR, MEM_READ: begin                     // same settings keep the address in ALUOut
                ALUSrcA = 1'b1;
                ALUSrcB = 2'd1;
                ExtOp   = 2'd1;
            end

            LOAD_WB: begin
                RegWrite = 1'b1;
                MemtoReg = (Opcode == `OP_LB) ? 2'd2 : 2'd1;
            end

            MEM_WRITE: MemWrite = 1'b1;

            SWAP_WB: begin                            // B still holds the old Reg[Rt]
                MemWrite = 1'b1;
                RegWrite = 1'b1;
                MemtoReg = 2'd1;
            end

            EXEC_R: begin
                ALUSrcA = 1'b1;
                case (Opcode)
                    `OP_SUB: ALUOp = `ALU_SUB;
                    `OP_AND: ALUOp = `ALU_AND;
                    `OP_OR:  ALUOp = `ALU_OR;
                    `OP_XOR: ALUOp = `ALU_XOR;
                    `OP_NOR: ALUOp = `ALU_NOR;
                    `OP_SLL: ALUOp = `ALU_SLL;
                    `OP_SRL: ALUOp = `ALU_SRL;
                    `OP_CLR: ALUOp = `ALU_AND;        // Rs = Rt = R0, so 0 & 0 = 0
                    default: ALUOp = `ALU_ADD;        // ADD, and MOVZ: A + B = A when B is 0
                endcase
            end

            EXEC_I: begin
                ALUSrcA = 1'b1;
                ALUSrcB = 2'd1;
                case (Opcode)
                    `OP_ANDI: ALUOp = `ALU_AND;       // zero-extended immediate
                    `OP_ORI:  ALUOp = `ALU_OR;        // zero-extended immediate
                    default:  ExtOp = 2'd1;           // ADDI: sign-extended immediate, ADD
                endcase
            end

            ALU_WB: RegWrite = (Opcode == `OP_MOVZ) ? BZero : 1'b1;

            BRANCH: begin                             // compare A and B by subtraction
                ALUSrcA  = 1'b1;
                ALUOp    = `ALU_SUB;
                PCSource = 2'd1;                      // branch target is in ALUOut
                PCWrite  = (Opcode == `OP_BEQ) ? Zero : ~Zero;
            end

            JR_PC: begin
                PCSource = 2'd2;
                PCWrite  = 1'b1;
            end

            default: ;                                // unused state codes: no action
        endcase
    end
endmodule
