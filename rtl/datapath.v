// datapath.v - datapath of the multi-cycle processor (owner: Jibreel)
// Registers PC, IR, A, B, ALUOut and MDR hold values between cycles.

module datapath (
    input             clk, reset,

    // control signals (see control.v)
    input             PCWrite, IRWrite,
    input      [1:0]  PCSource,
    input             RBSrc, RegDst, RegWrite,
    input      [1:0]  MemtoReg,
    input             ALUSrcA,
    input      [1:0]  ALUSrcB, ExtOp,
    input      [2:0]  ALUOp,

    // status sent to the control unit
    output     [4:0]  Opcode,
    output            Zero, BZero,

    // instruction memory
    output reg [15:0] PC,
    input      [15:0] Instruction,

    // data memory
    output reg [15:0] ALUOut,        // data address
    output reg [15:0] B,             // data to store
    input      [15:0] MemData
);
    reg  [15:0] IR, A, MDR;

    // ------------------------- instruction fields -------------------------
    assign Opcode = IR[15:11];
    wire [2:0] RA = IR[7:5];                          // Rs
    wire [2:0] RB = RBSrc  ? IR[10:8] : IR[4:2];      // Rt: I-type or R-type position
    wire [2:0] RW = RegDst ? 3'd7     : IR[10:8];     // R7 (JAL), or Rd / I-type Rt

    // ---------------------------- register file ---------------------------
    wire [15:0] BusA, BusB;
    reg  [15:0] BusW;

    reg_file u_reg_file (
        .clk(clk), .reset(reset),
        .RA(RA), .RB(RB), .BusA(BusA), .BusB(BusB),
        .RegWrite(RegWrite), .RW(RW), .BusW(BusW)
    );

    // --------------------------- extension unit ---------------------------
    wire [15:0] ImmSign, ImmZero, OffSign, ByteSign;

    extend u_extend (
        .Imm5(IR[4:0]), .Off11(IR[10:0]), .Byte(MDR[7:0]),
        .ImmSign(ImmSign), .ImmZero(ImmZero), .OffSign(OffSign), .ByteSign(ByteSign)
    );

    // ---------------------------- multiplexers ----------------------------
    reg [15:0] Imm, ALUInB, NextPC;

    always @(*)
        case (ExtOp)
            2'd0:    Imm = ImmZero;
            2'd1:    Imm = ImmSign;
            default: Imm = OffSign;
        endcase

    wire [15:0] ALUInA = ALUSrcA ? A : PC;

    always @(*)
        case (ALUSrcB)
            2'd0:    ALUInB = B;
            2'd1:    ALUInB = Imm;
            default: ALUInB = 16'd1;
        endcase

    always @(*)
        case (MemtoReg)
            2'd0:    BusW = ALUOut;
            2'd1:    BusW = MDR;
            default: BusW = ByteSign;
        endcase

    // --------------------------------- ALU --------------------------------
    wire [15:0] ALUResult;

    alu u_alu (
        .A(ALUInA), .B(ALUInB), .ALUOp(ALUOp),
        .Result(ALUResult), .Zero(Zero)
    );

    always @(*)
        case (PCSource)
            2'd0:    NextPC = ALUResult;
            2'd1:    NextPC = ALUOut;
            default: NextPC = A;
        endcase

    assign BZero = (B == 16'd0);

    // ------------------------------ registers -----------------------------
    // PC and IR have write enables. A, B, ALUOut and MDR load in every cycle.
    always @(posedge clk)
        if (reset) begin
            PC  <= 16'd0;   IR     <= 16'd0;
            A   <= 16'd0;   B      <= 16'd0;
            MDR <= 16'd0;   ALUOut <= 16'd0;
        end else begin
            if (PCWrite) PC <= NextPC;
            if (IRWrite) IR <= Instruction;
            A      <= BusA;
            B      <= BusB;
            ALUOut <= ALUResult;
            MDR    <= MemData;
        end
endmodule
