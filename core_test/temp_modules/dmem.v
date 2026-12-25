// TEMPORARY TEST STAND-IN - not a project deliverable.
// It exists only so Jibreel's CPU core can be tested before the real module arrives.
// Owner of the real module: Waleed (rtl/dmem.v). Interface: docs/interfaces.md
module dmem (
    input         clk, MemWrite,
    input  [15:0] Address, DataIn,
    output [15:0] DataOut
);
    reg [15:0] mem [0:65535];
    integer i;
    initial for (i = 0; i < 65536; i = i + 1) mem[i] = 16'd0;
    assign DataOut = mem[Address];
    always @(posedge clk)
        if (MemWrite) mem[Address] <= DataIn;
endmodule
