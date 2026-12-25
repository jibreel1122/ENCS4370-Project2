// tb_control.v - checks the Boolean equations of the design document against control.v (owner: Jibreel)
// Every opcode (0-31) is taken through all its states for every value of Zero and BZero.
// In every state all control signals and the next state must equal the equations below.
// The testbench also prints the state sequence and the number of cycles of each instruction.
`include "isa.vh"
`timescale 1ns/1ps
module tb_control;
    reg clk, reset, Zero, BZero;
    reg [4:0] Opcode;
    wire PCWrite, IRWrite, RBSrc, RegDst, RegWrite, MemWrite, ALUSrcA, InstrDone;
    wire [1:0] PCSource, MemtoReg, ALUSrcB, ExtOp;
    wire [2:0] ALUOp;

    control dut (.clk(clk), .reset(reset), .Opcode(Opcode), .Zero(Zero), .BZero(BZero),
        .PCWrite(PCWrite), .PCSource(PCSource), .IRWrite(IRWrite), .RBSrc(RBSrc), .RegDst(RegDst),
        .RegWrite(RegWrite), .MemtoReg(MemtoReg), .MemWrite(MemWrite), .ALUSrcA(ALUSrcA),
        .ALUSrcB(ALUSrcB), .ExtOp(ExtOp), .ALUOp(ALUOp), .InstrDone(InstrDone));

    // state decoder
    wire [3:0] S = dut.state;
    wire FETCH    = ~S[3] & ~S[2] & ~S[1] & ~S[0],  DECODE    = ~S[3] & ~S[2] & ~S[1] &  S[0];
    wire ADDR     = ~S[3] & ~S[2] &  S[1] & ~S[0],  MEM_READ  = ~S[3] & ~S[2] &  S[1] &  S[0];
    wire LOAD_WB  = ~S[3] &  S[2] & ~S[1] & ~S[0],  MEM_WRITE = ~S[3] &  S[2] & ~S[1] &  S[0];
    wire EXEC_R   = ~S[3] &  S[2] &  S[1] & ~S[0],  ALU_WB    = ~S[3] &  S[2] &  S[1] &  S[0];
    wire BRANCH   =  S[3] & ~S[2] & ~S[1] & ~S[0],  EXEC_I    =  S[3] & ~S[2] & ~S[1] &  S[0];
    wire SWAP_WB  =  S[3] & ~S[2] &  S[1] & ~S[0],  JR_PC     =  S[3] & ~S[2] &  S[1] &  S[0];

    // opcode decoder
    wire ADD  = Opcode == 13, SUB  = Opcode == 6,  AND  = Opcode == 19, OR   = Opcode == 24;
    wire XOR  = Opcode == 2,  NOR  = Opcode == 28, SLL  = Opcode == 9,  SRL  = Opcode == 22;
    wire CLR  = Opcode == 15, JR   = Opcode == 30, MOVZ = Opcode == 4,  ADDI = Opcode == 17;
    wire ANDI = Opcode == 8,  ORI  = Opcode == 26, LW   = Opcode == 11, LB   = Opcode == 21;
    wire SW   = Opcode == 3,  SWAP = Opcode == 27, BEQ  = Opcode == 12, BNE  = Opcode == 31;
    wire J    = Opcode == 25, JAL  = Opcode == 1;
    wire RTYPE  = ADD | SUB | AND | OR | XOR | NOR | SLL | SRL | CLR | MOVZ;     // without JR
    wire ITYPE  = ADDI | ANDI | ORI;
    wire MEM    = LW | LB | SW | SWAP;
    wire BR     = BEQ | BNE;
    wire JUMP   = J | JAL;

    // ----------------------------- equations -----------------------------
    wire [21:0] eq, hw;
    assign eq[0]  = DECODE | JR_PC | BRANCH & (BEQ & Zero | BNE & ~Zero);          // PCWrite
    assign eq[1]  = JR_PC;                                                         // PCSource1
    assign eq[2]  = DECODE & ~JUMP | BRANCH;                                       // PCSource0
    assign eq[3]  = FETCH;                                                         // IRWrite
    assign eq[4]  = SW | SWAP | BEQ | BNE;                                         // RBSrc
    assign eq[5]  = DECODE & JAL;                                                  // RegDst
    assign eq[6]  = DECODE & JAL | LOAD_WB | SWAP_WB | ALU_WB & (~MOVZ | BZero);   // RegWrite
    assign eq[7]  = LOAD_WB & LB;                                                  // MemtoReg1
    assign eq[8]  = LOAD_WB & LW | SWAP_WB;                                        // MemtoReg0
    assign eq[9]  = MEM_WRITE | SWAP_WB;                                           // MemWrite
    assign eq[10] = ADDR | MEM_READ | EXEC_R | EXEC_I | BRANCH;                    // ALUSrcA
    assign eq[11] = FETCH;                                                         // ALUSrcB1
    assign eq[12] = DECODE | ADDR | MEM_READ | EXEC_I;                             // ALUSrcB0
    assign eq[13] = DECODE & JUMP;                                                 // ExtOp1
    assign eq[14] = DECODE & ~JUMP | ADDR | MEM_READ | EXEC_I & ADDI;              // ExtOp0
    assign eq[15] = EXEC_R & (XOR | NOR | SLL | SRL);                              // ALUOp2
    assign eq[16] = EXEC_R & (AND | OR | SLL | SRL | CLR) | EXEC_I & (ANDI | ORI); // ALUOp1
    assign eq[17] = EXEC_R & (SUB | OR | NOR | SRL) | EXEC_I & ORI | BRANCH;       // ALUOp0
    assign eq[18] = DECODE & (ITYPE | BR | JR) | MEM_READ & SWAP;                  // NS3
    assign eq[19] = DECODE & RTYPE | ADDR & SW | MEM_READ & ~SWAP | EXEC_R | EXEC_I;          // NS2
    assign eq[20] = DECODE & (MEM | RTYPE | JR) | ADDR & ~SW | MEM_READ & SWAP | EXEC_R | EXEC_I; // NS1
    assign eq[21] = FETCH | DECODE & (ITYPE | JR) | ADDR | EXEC_R | EXEC_I;        // NS0
    // ----------------------------------------------------------------------

    assign hw = {dut.next_state[0], dut.next_state[1], dut.next_state[2], dut.next_state[3],
                 ALUOp[0], ALUOp[1], ALUOp[2], ExtOp[0], ExtOp[1], ALUSrcB[0], ALUSrcB[1], ALUSrcA,
                 MemWrite, MemtoReg[0], MemtoReg[1], RegWrite, RegDst, RBSrc, IRWrite,
                 PCSource[0], PCSource[1], PCWrite};

    integer op, flags, cycles, errors, checks;
    reg [15:0] visited;

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        errors = 0; checks = 0; visited = 0;
        for (op = 0; op < 32; op = op + 1)
            for (flags = 0; flags < 4; flags = flags + 1) begin
                reset = 1; Opcode = op[4:0]; {Zero, BZero} = flags[1:0];
                @(posedge clk); #1 reset = 0;
                cycles = 0;
                if (flags == 0) $write("opcode %2d: states", op);
                while (cycles == 0 || S != 0) begin
                    #2;
                    visited[S] = 1;
                    checks = checks + 1;
                    if (eq !== hw || InstrDone !== (dut.next_state == 0)) begin
                        errors = errors + 1;
                        $display("\n  MISMATCH opcode %0d state %0d flags %b: equations %b control.v %b",
                                 op, S, flags[1:0], eq, hw);
                    end
                    if (flags == 0) $write(" %0d", S);
                    cycles = cycles + 1;
                    @(posedge clk); #1;
                end
                if (flags == 0) $display("   (%0d cycles)", cycles);
            end
        if (visited !== 16'h0FFF) begin errors = errors + 1; $display("states not visited: %b", ~visited); end
        if (errors == 0) $display("RESULT: PASS  (%0d state/input combinations, 22 equations each)", checks);
        else             $display("RESULT: FAIL  (%0d errors)", errors);
        $finish;
    end
endmodule
