// TEMPORARY TEST STAND-IN - not a project deliverable.
// It exists only so Jibreel's CPU core can be tested before the real module arrives.
// Owner of the real module: Waleed (rtl/imem.v). Interface: docs/interfaces.md
module imem (
    input  [15:0] Address,
    output [15:0] Instruction
);
    reg [15:0] mem [0:65535];
    integer i;
    initial for (i = 0; i < 65536; i = i + 1) mem[i] = 16'd0;
    assign Instruction = mem[Address];
endmodule
