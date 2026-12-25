// TEMPORARY TEST STAND-IN - not a project deliverable.
// It exists only so Jibreel's CPU core can be tested before the real module arrives.
// Owner of the real module: Sadeel (rtl/reg_file.v). Interface: docs/interfaces.md
module reg_file (
    input         clk, reset,
    input  [2:0]  RA, RB, RW,
    input         RegWrite,
    input  [15:0] BusW,
    output [15:0] BusA, BusB
);
    reg [15:0] regs [0:7];
    integer i;
    assign BusA = regs[RA];
    assign BusB = regs[RB];
    always @(posedge clk)
        if (reset)
            for (i = 0; i < 8; i = i + 1) regs[i] <= 16'd0;
        else if (RegWrite && RW != 3'd0)
            regs[RW] <= BusW;
endmodule
