// TEMPORARY TEST STAND-IN - not a project deliverable.
// It exists only so Jibreel's CPU core can be tested before the real module arrives.
// Owner of the real module: Sadeel (rtl/extend.v). Interface: docs/interfaces.md
module extend (
    input  [4:0]  Imm5,
    input  [10:0] Off11,
    input  [7:0]  Byte,
    output [15:0] ImmSign, ImmZero, OffSign, ByteSign
);
    assign ImmSign  = {{11{Imm5[4]}}, Imm5};
    assign ImmZero  = {11'd0, Imm5};
    assign OffSign  = {{5{Off11[10]}}, Off11};
    assign ByteSign = {{8{Byte[7]}}, Byte};
endmodule
