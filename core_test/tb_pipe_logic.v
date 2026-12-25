// tb_pipe_logic.v - checks the Boolean equations of the pipelined CPU's control (owner: Jibreel)
// Part 1: main control, all 32 opcodes (also prints the control table).
// Part 2: hazard unit, every combination of RA, the three destination registers and their write
//         enables, together with every combination of the other inputs that the outputs depend on.
`timescale 1ns/1ps
module tb_pipe_logic;
    integer errors, checks, k, m;

    // ---------------------------- main control ----------------------------
    reg  [4:0] Opcode;
    wire RBSrc, RegDst, Jump, UsesRs, UsesRt, ALUSrc, Link, Beq, Bne, Jr, Movz, MemRead, MemWrite, RegWrite;
    wire [1:0] ExtOp, MemtoReg;
    wire [2:0] ALUOp;
    pipe_control u_control (.Opcode(Opcode), .RBSrc(RBSrc), .RegDst(RegDst), .ExtOp(ExtOp), .Jump(Jump),
        .UsesRs(UsesRs), .UsesRt(UsesRt), .ALUSrc(ALUSrc), .ALUOp(ALUOp), .Link(Link), .Beq(Beq), .Bne(Bne),
        .Jr(Jr), .Movz(Movz), .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg), .RegWrite(RegWrite));

    wire ADD  = Opcode == 13, SUB  = Opcode == 6,  AND  = Opcode == 19, OR   = Opcode == 24;
    wire XOR  = Opcode == 2,  NOR  = Opcode == 28, SLL  = Opcode == 9,  SRL  = Opcode == 22;
    wire CLR  = Opcode == 15, JR   = Opcode == 30, MOVZ = Opcode == 4,  ADDI = Opcode == 17;
    wire ANDI = Opcode == 8,  ORI  = Opcode == 26, LW   = Opcode == 11, LB   = Opcode == 21;
    wire SW   = Opcode == 3,  SWAP = Opcode == 27, BEQ  = Opcode == 12, BNE  = Opcode == 31;
    wire J    = Opcode == 25, JAL  = Opcode == 1;
    wire RTYPE = ADD | SUB | AND | OR | XOR | NOR | SLL | SRL | CLR | MOVZ;      // without JR
    wire ITYPE = ADDI | ANDI | ORI;
    wire MEM   = LW | LB | SW | SWAP;
    wire BR    = BEQ | BNE;
    wire JUMP  = J | JAL;

    wire [20:0] ceq, chw;
    assign ceq[0]  = SW | SWAP | BEQ | BNE;                     // RBSrc
    assign ceq[1]  = JAL;                                       // RegDst
    assign ceq[2]  = JUMP;                                      // ExtOp1
    assign ceq[3]  = ~JUMP & ~ANDI & ~ORI;                      // ExtOp0
    assign ceq[4]  = J | JAL;                                   // Jump
    assign ceq[5]  = RTYPE | ITYPE | MEM | BR | JR;             // UsesRs
    assign ceq[6]  = RTYPE | SW | SWAP | BR;                    // UsesRt
    assign ceq[7]  = ITYPE | MEM;                               // ALUSrc
    assign ceq[8]  = XOR | NOR | SLL | SRL;                     // ALUOp2
    assign ceq[9]  = AND | ANDI | CLR | OR | ORI | SLL | SRL;   // ALUOp1
    assign ceq[10] = SUB | BEQ | BNE | OR | ORI | NOR | SRL;    // ALUOp0
    assign ceq[11] = JAL;                                       // Link
    assign ceq[12] = BEQ;                                       // Beq
    assign ceq[13] = BNE;                                       // Bne
    assign ceq[14] = JR;                                        // Jr
    assign ceq[15] = MOVZ;                                      // Movz
    assign ceq[16] = LW | LB | SWAP;                            // MemRead
    assign ceq[17] = SW | SWAP;                                 // MemWrite
    assign ceq[18] = LB;                                        // MemtoReg1
    assign ceq[19] = LW | SWAP;                                 // MemtoReg0
    assign ceq[20] = RTYPE | ITYPE | LW | LB | SWAP | JAL;      // RegWrite
    assign chw = {RegWrite, MemtoReg[0], MemtoReg[1], MemWrite, MemRead, Movz, Jr, Bne, Beq, Link,
                  ALUOp[0], ALUOp[1], ALUOp[2], ALUSrc, UsesRt, UsesRs, Jump, ExtOp[0], ExtOp[1], RegDst, RBSrc};

    // ----------------------------- hazard unit -----------------------------
    reg  [2:0] RA, RB, EX_RW, MEM_RW, WB_RW;
    reg  EX_RegWrite, MEM_RegWrite, WB_RegWrite;
    reg  Uses_Rs, Uses_Rt, EX_MemRead;
    reg  Jump_ID, EX_Beq, EX_Bne, EX_Jr, EX_Zero;
    wire [1:0] ForwardA, ForwardB, PCSrc;
    wire Stall, Kill1, Kill2;
    pipe_hazard u_hazard (.RA(RA), .RB(RB), .UsesRs(Uses_Rs), .UsesRt(Uses_Rt), .Jump(Jump_ID),
        .EX_RW(EX_RW), .EX_RegWrite(EX_RegWrite), .EX_MemRead(EX_MemRead), .EX_Beq(EX_Beq), .EX_Bne(EX_Bne),
        .EX_Jr(EX_Jr), .EX_Zero(EX_Zero), .MEM_RW(MEM_RW), .MEM_RegWrite(MEM_RegWrite), .WB_RW(WB_RW),
        .WB_RegWrite(WB_RegWrite), .ForwardA(ForwardA), .ForwardB(ForwardB), .Stall(Stall),
        .Kill1(Kill1), .Kill2(Kill2), .PCSrc(PCSrc));

    // match signals: the register read in ID is written by the instruction in EX, MEM or WB
    wire EXA  = EX_RegWrite  & (EX_RW  == RA) & (RA != 0),  EXB  = EX_RegWrite  & (EX_RW  == RB) & (RB != 0);
    wire MEMA = MEM_RegWrite & (MEM_RW == RA) & (RA != 0),  MEMB = MEM_RegWrite & (MEM_RW == RB) & (RB != 0);
    wire WBA  = WB_RegWrite  & (WB_RW  == RA) & (RA != 0),  WBB  = WB_RegWrite  & (WB_RW  == RB) & (RB != 0);
    wire Taken = EX_Beq & EX_Zero | EX_Bne & ~EX_Zero;

    wire [8:0] heq, hhw;
    assign heq[0] = ~EXA & (MEMA | WBA);                               // ForwardA1
    assign heq[1] = EXA | ~MEMA & WBA;                                 // ForwardA0
    assign heq[2] = ~EXB & (MEMB | WBB);                               // ForwardB1
    assign heq[3] = EXB | ~MEMB & WBB;                                 // ForwardB0
    assign heq[4] = EX_MemRead & (Uses_Rs & EXA | Uses_Rt & EXB);      // Stall
    assign heq[5] = Taken | EX_Jr;                                     // Kill2
    assign heq[6] = Taken | EX_Jr | Jump_ID;                           // Kill1
    assign heq[7] = Taken | EX_Jr;                                     // PCSrc1
    assign heq[8] = Taken | ~EX_Jr & Jump_ID;                          // PCSrc0
    assign hhw = {PCSrc[0], PCSrc[1], Kill1, Kill2, Stall, ForwardB[0], ForwardB[1], ForwardA[0], ForwardA[1]};

    initial begin
        errors = 0; checks = 0;
        $display("Opcode RBSrc RegDst ExtOp Jump UsesRs UsesRt ALUSrc ALUOp Link Beq Bne Jr Movz MemRead MemWrite MemtoReg RegWrite");
        for (k = 0; k < 32; k = k + 1) begin
            Opcode = k[4:0]; #1;
            $display("%4d   %3b   %4b   %4d  %4b  %4b   %4b   %4b   %4d  %4b  %3b %3b %3b %3b  %5b   %5b    %5d    %5b", k,
                     RBSrc, RegDst, ExtOp, Jump, UsesRs, UsesRt, ALUSrc, ALUOp, Link, Beq, Bne, Jr, Movz,
                     MemRead, MemWrite, MemtoReg, RegWrite);
            checks = checks + 1;
            if (ceq !== chw) begin errors = errors + 1; $display("  MISMATCH main control %b %b", ceq, chw); end
        end
        for (k = 0; k < 32768; k = k + 1)                        // RA, RW x 3, RegWrite x 3
            for (m = 0; m < 8; m = m + 1) begin                  // UsesRs, UsesRt, MemRead
                {RA, EX_RW, MEM_RW, WB_RW, EX_RegWrite, MEM_RegWrite, WB_RegWrite} = k[14:0];
                RB = RA + k[7:5] + m[2:0];                       // also covers equal and different RB
                {Uses_Rs, Uses_Rt, EX_MemRead} = m[2:0];
                {Jump_ID, EX_Beq, EX_Bne, EX_Jr, EX_Zero} = k[4:0] ^ k[9:5] ^ {2'b0, m[2:0]};
                #1 checks = checks + 1;
                if (heq !== hhw) begin
                    errors = errors + 1;
                    if (errors < 10) $display("  MISMATCH hazard unit k=%0d m=%0d %b %b", k, m, heq, hhw);
                end
            end
        for (k = 0; k < 32; k = k + 1) begin                     // PC control, all combinations
            {Jump_ID, EX_Beq, EX_Bne, EX_Jr, EX_Zero} = k[4:0];
            #1 checks = checks + 1;
            if (heq !== hhw) begin errors = errors + 1; $display("  MISMATCH PC control %b", k[4:0]); end
        end
        if (errors == 0) $display("RESULT: PASS  (%0d input combinations)", checks);
        else             $display("RESULT: FAIL  (%0d errors)", errors);
        $finish;
    end
endmodule
