// pipe_datapath.v - five-stage datapath and pipeline registers (owner: Jibreel)
// A signal that starts with IFID_, IDEX_, EXMEM_ or MEMWB_ is stored in that pipeline register.

module pipe_datapath (
    input             clk, reset,

    // control signals of the instruction in ID (see pipe_control.v)
    input             RBSrc, RegDst,
    input      [1:0]  ExtOp,
    input             ALUSrc,
    input      [2:0]  ALUOp,
    input             Link, Beq, Bne, Jr, Movz,
    input             MemRead, MemWrite,
    input      [1:0]  MemtoReg,
    input             RegWrite,

    // from the hazard unit (see pipe_hazard.v)
    input      [1:0]  ForwardA, ForwardB,
    input             Stall, Kill1, Kill2,
    input      [1:0]  PCSrc,

    // to the control and hazard units
    output     [4:0]  Opcode,
    output     [2:0]  RA, RB,
    output reg [2:0]  IDEX_RW, EXMEM_RW, MEMWB_RW,
    output            EX_RegWrite,
    output reg        IDEX_MemRead, IDEX_Beq, IDEX_Bne, IDEX_Jr,
    output            EX_Zero,
    output reg        EXMEM_RegWrite, MEMWB_RegWrite,

    // memories
    output reg [15:0] PC,
    input      [15:0] Instruction,
    output reg        EXMEM_MemWrite,
    output reg [15:0] EXMEM_Result,          // ALU result = data address
    output reg [15:0] EXMEM_B,               // data to store
    input      [15:0] MemData,

    output reg        MEMWB_Valid            // 1 when a real instruction completes
);
    // pipeline registers used only inside this module
    reg [15:0] IFID_PC, IFID_NPC, IFID_Inst;
    reg        IFID_Valid;

    reg [15:0] IDEX_A, IDEX_B, IDEX_Imm, IDEX_BTA, IDEX_NPC;
    reg        IDEX_ALUSrc, IDEX_Link, IDEX_Movz, IDEX_MemWrite, IDEX_RegWrite, IDEX_Valid;
    reg [2:0]  IDEX_ALUOp;
    reg [1:0]  IDEX_MemtoReg;

    reg [1:0]  EXMEM_MemtoReg;
    reg        EXMEM_Valid;

    reg [15:0] MEMWB_Data;

    // ============================ IF: fetch ============================
    wire [15:0] NPC = PC + 16'd1;
    wire [15:0] Target;                       // computed in ID
    reg  [15:0] NextPC;

    always @(*)
        case (PCSrc)
            2'd0:    NextPC = NPC;
            2'd1:    NextPC = Target;         // J, JAL
            2'd2:    NextPC = IDEX_A;         // JR
            default: NextPC = IDEX_BTA;       // taken branch
        endcase

    always @(posedge clk)
        if (reset)       PC <= 16'd0;
        else if (!Stall) PC <= NextPC;

    always @(posedge clk)
        if (reset || Kill1) begin
            IFID_PC   <= 16'd0;   IFID_NPC   <= 16'd0;
            IFID_Inst <= 16'd0;   IFID_Valid <= 1'b0;
        end else if (!Stall) begin
            IFID_PC   <= PC;          IFID_NPC   <= NPC;
            IFID_Inst <= Instruction; IFID_Valid <= 1'b1;
        end

    // ================= ID: decode, register read, forward =================
    assign Opcode = IFID_Inst[15:11];
    assign RA     = IFID_Inst[7:5];                              // Rs
    assign RB     = RBSrc  ? IFID_Inst[10:8] : IFID_Inst[4:2];   // Rt: I-type or R-type position
    wire [2:0] RW = RegDst ? 3'd7            : IFID_Inst[10:8];  // R7 (JAL), or Rd / I-type Rt

    wire [15:0] BusA, BusB;
    reg_file u_reg_file (
        .clk(clk), .reset(reset),
        .RA(RA), .RB(RB), .BusA(BusA), .BusB(BusB),
        .RegWrite(MEMWB_RegWrite), .RW(MEMWB_RW), .BusW(MEMWB_Data)
    );

    // Imm5 and Off11 are extended in ID; the loaded byte (LB) is extended in MEM.
    wire [15:0] ImmSign, ImmZero, OffSign, ByteSign;
    extend u_extend (
        .Imm5(IFID_Inst[4:0]), .Off11(IFID_Inst[10:0]), .Byte(MemData[7:0]),
        .ImmSign(ImmSign), .ImmZero(ImmZero), .OffSign(OffSign), .ByteSign(ByteSign)
    );

    reg [15:0] Imm;
    always @(*)
        case (ExtOp)
            2'd0:    Imm = ImmZero;
            2'd1:    Imm = ImmSign;
            default: Imm = OffSign;
        endcase

    assign Target = IFID_PC + Imm;            // jump target, or branch target used later in EX

    wire [15:0] EX_Result;
    reg  [15:0] MEM_Data;
    reg  [15:0] A, B;                         // operands after forwarding
    always @(*) begin
        case (ForwardA)
            2'd0:    A = BusA;
            2'd1:    A = EX_Result;
            2'd2:    A = MEM_Data;
            default: A = MEMWB_Data;
        endcase
        case (ForwardB)
            2'd0:    B = BusB;
            2'd1:    B = EX_Result;
            2'd2:    B = MEM_Data;
            default: B = MEMWB_Data;
        endcase
    end

    always @(posedge clk)
        if (reset || Stall || Kill2) begin    // bubble: no writes, no branch
            IDEX_A        <= 16'd0;   IDEX_B        <= 16'd0;   IDEX_Imm      <= 16'd0;
            IDEX_BTA      <= 16'd0;   IDEX_NPC      <= 16'd0;   IDEX_RW       <= 3'd0;
            IDEX_ALUSrc   <= 1'b0;    IDEX_ALUOp    <= 3'd0;    IDEX_Link     <= 1'b0;
            IDEX_Beq      <= 1'b0;    IDEX_Bne      <= 1'b0;    IDEX_Jr       <= 1'b0;
            IDEX_Movz     <= 1'b0;    IDEX_MemRead  <= 1'b0;    IDEX_MemWrite <= 1'b0;
            IDEX_MemtoReg <= 2'd0;    IDEX_RegWrite <= 1'b0;    IDEX_Valid    <= 1'b0;
        end else begin
            IDEX_A        <= A;         IDEX_B        <= B;         IDEX_Imm      <= Imm;
            IDEX_BTA      <= Target;    IDEX_NPC      <= IFID_NPC;  IDEX_RW       <= RW;
            IDEX_ALUSrc   <= ALUSrc;    IDEX_ALUOp    <= ALUOp;     IDEX_Link     <= Link;
            IDEX_Beq      <= Beq;       IDEX_Bne      <= Bne;       IDEX_Jr       <= Jr;
            IDEX_Movz     <= Movz;      IDEX_MemRead  <= MemRead;   IDEX_MemWrite <= MemWrite;
            IDEX_MemtoReg <= MemtoReg;  IDEX_RegWrite <= RegWrite;  IDEX_Valid    <= IFID_Valid;
        end

    // =========================== EX: execute ===========================
    wire [15:0] ALUResult;
    alu u_alu (
        .A(IDEX_A), .B(IDEX_ALUSrc ? IDEX_Imm : IDEX_B), .ALUOp(IDEX_ALUOp),
        .Result(ALUResult), .Zero(EX_Zero)
    );

    assign EX_Result   = IDEX_Link ? IDEX_NPC : ALUResult;            // JAL writes PC + 1
    assign EX_RegWrite = IDEX_RegWrite && !(IDEX_Movz && IDEX_B != 16'd0);

    always @(posedge clk)
        if (reset) begin
            EXMEM_Result   <= 16'd0;   EXMEM_B        <= 16'd0;   EXMEM_RW    <= 3'd0;
            EXMEM_MemWrite <= 1'b0;    EXMEM_MemtoReg <= 2'd0;
            EXMEM_RegWrite <= 1'b0;    EXMEM_Valid    <= 1'b0;
        end else begin
            EXMEM_Result   <= EX_Result;       EXMEM_B        <= IDEX_B;         EXMEM_RW <= IDEX_RW;
            EXMEM_MemWrite <= IDEX_MemWrite;   EXMEM_MemtoReg <= IDEX_MemtoReg;
            EXMEM_RegWrite <= EX_RegWrite;     EXMEM_Valid    <= IDEX_Valid;
        end

    // ======================== MEM: data memory ========================
    // SWAP reads the old word during the cycle and writes B at the clock edge that ends it.
    always @(*)
        case (EXMEM_MemtoReg)
            2'd0:    MEM_Data = EXMEM_Result;
            2'd1:    MEM_Data = MemData;      // LW, SWAP
            default: MEM_Data = ByteSign;     // LB
        endcase

    always @(posedge clk)
        if (reset) begin
            MEMWB_Data     <= 16'd0;   MEMWB_RW    <= 3'd0;
            MEMWB_RegWrite <= 1'b0;    MEMWB_Valid <= 1'b0;
        end else begin
            MEMWB_Data     <= MEM_Data;         MEMWB_RW    <= EXMEM_RW;
            MEMWB_RegWrite <= EXMEM_RegWrite;   MEMWB_Valid <= EXMEM_Valid;
        end

    // ========================= WB: write back =========================
    // The register file (in ID) is written with MEMWB_Data.
endmodule
