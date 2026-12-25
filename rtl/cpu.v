// cpu.v - multi-cycle 16-bit RISC processor, top level (owner: Jibreel)
// Connects the control unit, the datapath and the two memories.

module cpu (
    input         clk, reset,
    output [15:0] PCOut,       // current PC
    output        InstrDone    // 1 in the last cycle of an instruction
);
    wire        PCWrite, IRWrite, RBSrc, RegDst, RegWrite, MemWrite, ALUSrcA;
    wire [1:0]  PCSource, MemtoReg, ALUSrcB, ExtOp;
    wire [2:0]  ALUOp;
    wire [4:0]  Opcode;
    wire        Zero, BZero;
    wire [15:0] PC, Instruction, ALUOut, B, MemData;

    assign PCOut = PC;

    control u_control (
        .clk(clk), .reset(reset),
        .Opcode(Opcode), .Zero(Zero), .BZero(BZero),
        .PCWrite(PCWrite), .PCSource(PCSource), .IRWrite(IRWrite),
        .RBSrc(RBSrc), .RegDst(RegDst), .RegWrite(RegWrite), .MemtoReg(MemtoReg),
        .MemWrite(MemWrite),
        .ALUSrcA(ALUSrcA), .ALUSrcB(ALUSrcB), .ExtOp(ExtOp), .ALUOp(ALUOp),
        .InstrDone(InstrDone)
    );

    datapath u_datapath (
        .clk(clk), .reset(reset),
        .PCWrite(PCWrite), .PCSource(PCSource), .IRWrite(IRWrite),
        .RBSrc(RBSrc), .RegDst(RegDst), .RegWrite(RegWrite), .MemtoReg(MemtoReg),
        .ALUSrcA(ALUSrcA), .ALUSrcB(ALUSrcB), .ExtOp(ExtOp), .ALUOp(ALUOp),
        .Opcode(Opcode), .Zero(Zero), .BZero(BZero),
        .PC(PC), .Instruction(Instruction),
        .ALUOut(ALUOut), .B(B), .MemData(MemData)
    );

    imem u_imem (.Address(PC), .Instruction(Instruction));

    // dmem has no reset input, so a store is blocked here while reset is 1
    dmem u_dmem (.clk(clk), .MemWrite(MemWrite & ~reset),
                 .Address(ALUOut), .DataIn(B), .DataOut(MemData));
endmodule
