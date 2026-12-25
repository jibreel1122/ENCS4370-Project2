// pipe_cpu.v - five-stage pipelined 16-bit RISC processor, top level (owner: Jibreel, bonus)
// Same instruction set, memories and top-level ports as the multi-cycle cpu.v.

module pipe_cpu (
    input         clk, reset,
    output [15:0] PCOut,       // PC of the instruction being fetched
    output        InstrDone    // 1 when an instruction completes (it is in WB)
);
    // control signals decoded in ID
    wire        RBSrc, RegDst, Jump, UsesRs, UsesRt, ALUSrc, Link, Beq, Bne, Jr, Movz;
    wire        MemRead, MemWrite, RegWrite;
    wire [1:0]  ExtOp, MemtoReg;
    wire [2:0]  ALUOp;
    wire [4:0]  Opcode;

    // hazard unit
    wire [2:0]  RA, RB, EX_RW, MEM_RW, WB_RW;
    wire        EX_RegWrite, EX_MemRead, EX_Beq, EX_Bne, EX_Jr, EX_Zero;
    wire        MEM_RegWrite, WB_RegWrite;
    wire [1:0]  ForwardA, ForwardB, PCSrc;
    wire        Stall, Kill1, Kill2;

    // memories
    wire [15:0] PC, Instruction, DataAddress, StoreData, MemData;
    wire        MEM_MemWrite;

    assign PCOut = PC;

    pipe_control u_control (
        .Opcode(Opcode),
        .RBSrc(RBSrc), .RegDst(RegDst), .ExtOp(ExtOp), .Jump(Jump), .UsesRs(UsesRs), .UsesRt(UsesRt),
        .ALUSrc(ALUSrc), .ALUOp(ALUOp), .Link(Link), .Beq(Beq), .Bne(Bne), .Jr(Jr), .Movz(Movz),
        .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg), .RegWrite(RegWrite)
    );

    pipe_hazard u_hazard (
        .RA(RA), .RB(RB), .UsesRs(UsesRs), .UsesRt(UsesRt), .Jump(Jump),
        .EX_RW(EX_RW), .EX_RegWrite(EX_RegWrite), .EX_MemRead(EX_MemRead),
        .EX_Beq(EX_Beq), .EX_Bne(EX_Bne), .EX_Jr(EX_Jr), .EX_Zero(EX_Zero),
        .MEM_RW(MEM_RW), .MEM_RegWrite(MEM_RegWrite), .WB_RW(WB_RW), .WB_RegWrite(WB_RegWrite),
        .ForwardA(ForwardA), .ForwardB(ForwardB),
        .Stall(Stall), .Kill1(Kill1), .Kill2(Kill2), .PCSrc(PCSrc)
    );

    pipe_datapath u_datapath (
        .clk(clk), .reset(reset),
        .RBSrc(RBSrc), .RegDst(RegDst), .ExtOp(ExtOp),
        .ALUSrc(ALUSrc), .ALUOp(ALUOp), .Link(Link), .Beq(Beq), .Bne(Bne), .Jr(Jr), .Movz(Movz),
        .MemRead(MemRead), .MemWrite(MemWrite), .MemtoReg(MemtoReg), .RegWrite(RegWrite),
        .ForwardA(ForwardA), .ForwardB(ForwardB),
        .Stall(Stall), .Kill1(Kill1), .Kill2(Kill2), .PCSrc(PCSrc),
        .Opcode(Opcode), .RA(RA), .RB(RB),
        .IDEX_RW(EX_RW), .EXMEM_RW(MEM_RW), .MEMWB_RW(WB_RW),
        .EX_RegWrite(EX_RegWrite), .IDEX_MemRead(EX_MemRead),
        .IDEX_Beq(EX_Beq), .IDEX_Bne(EX_Bne), .IDEX_Jr(EX_Jr), .EX_Zero(EX_Zero),
        .EXMEM_RegWrite(MEM_RegWrite), .MEMWB_RegWrite(WB_RegWrite),
        .PC(PC), .Instruction(Instruction),
        .EXMEM_MemWrite(MEM_MemWrite), .EXMEM_Result(DataAddress), .EXMEM_B(StoreData),
        .MemData(MemData), .MEMWB_Valid(InstrDone)
    );

    imem u_imem (.Address(PC), .Instruction(Instruction));

    // dmem has no reset input, so a store is blocked here while reset is 1
    dmem u_dmem (.clk(clk), .MemWrite(MEM_MemWrite & ~reset),
                 .Address(DataAddress), .DataIn(StoreData), .DataOut(MemData));
endmodule
