// pipe_hazard.v - hazard unit of the pipelined processor (owner: Jibreel)
// Data hazards:    forward the newest value to ID; stall one cycle after a load.
// Control hazards: choose the next PC and cancel wrongly fetched instructions.

module pipe_hazard (
    // instruction in ID
    input      [2:0] RA, RB,
    input            UsesRs, UsesRt,
    input            Jump,
    // instruction in EX
    input      [2:0] EX_RW,
    input            EX_RegWrite,            // already 0 for a MOVZ whose condition is false
    input            EX_MemRead,
    input            EX_Beq, EX_Bne, EX_Jr, EX_Zero,
    // instructions in MEM and WB
    input      [2:0] MEM_RW,
    input            MEM_RegWrite,
    input      [2:0] WB_RW,
    input            WB_RegWrite,

    output reg [1:0] ForwardA, ForwardB,     // 0: register file  1: EX  2: MEM  3: WB
    output           Stall,                  // hold PC and IF/ID, put a bubble in ID/EX
    output           Kill1,                  // cancel the instruction being fetched (IF)
    output           Kill2,                  // cancel the instruction in ID
    output reg [1:0] PCSrc                   // 0: PC + 1  1: jump target  2: register (JR)  3: branch target
);
    // ----------------------------- forwarding -----------------------------
    // The youngest matching instruction wins. R0 is never forwarded.
    always @(*) begin
        if      (EX_RegWrite  && EX_RW  == RA && RA != 3'd0) ForwardA = 2'd1;
        else if (MEM_RegWrite && MEM_RW == RA && RA != 3'd0) ForwardA = 2'd2;
        else if (WB_RegWrite  && WB_RW  == RA && RA != 3'd0) ForwardA = 2'd3;
        else                                                 ForwardA = 2'd0;

        if      (EX_RegWrite  && EX_RW  == RB && RB != 3'd0) ForwardB = 2'd1;
        else if (MEM_RegWrite && MEM_RW == RB && RB != 3'd0) ForwardB = 2'd2;
        else if (WB_RegWrite  && WB_RW  == RB && RB != 3'd0) ForwardB = 2'd3;
        else                                                 ForwardB = 2'd0;
    end

    // ------------------------------- stall --------------------------------
    // A load in EX has no data yet. One cycle later the value comes from MEM.
    assign Stall = EX_MemRead && ((UsesRs && ForwardA == 2'd1) ||
                                  (UsesRt && ForwardB == 2'd1));

    // ----------------------------- PC control -----------------------------
    // J and JAL are resolved in ID; BEQ, BNE and JR in EX. Branches are predicted not taken.
    wire Taken = (EX_Beq && EX_Zero) || (EX_Bne && !EX_Zero);

    assign Kill2 = Taken || EX_Jr;
    assign Kill1 = Kill2 || Jump;

    always @(*)
        if      (Taken) PCSrc = 2'd3;        // the older instruction (in EX) has priority
        else if (EX_Jr) PCSrc = 2'd2;
        else if (Jump)  PCSrc = 2'd1;
        else            PCSrc = 2'd0;
endmodule
