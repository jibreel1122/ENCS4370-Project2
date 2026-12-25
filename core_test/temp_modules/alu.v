// TEMPORARY TEST STAND-IN - not a project deliverable.
// It exists only so Jibreel's CPU core can be tested before the real module arrives.
// Owner of the real module: Sadeel (rtl/alu.v). Interface: docs/interfaces.md
`include "isa.vh"
module alu (
    input      [15:0] A, B,
    input      [2:0]  ALUOp,
    output reg [15:0] Result,
    output            Zero
);
    always @(*)
        case (ALUOp)
            `ALU_ADD: Result = A + B;
            `ALU_SUB: Result = A - B;
            `ALU_AND: Result = A & B;
            `ALU_OR:  Result = A | B;
            `ALU_XOR: Result = A ^ B;
            `ALU_NOR: Result = ~(A | B);
            `ALU_SLL: Result = A << B[3:0];
            default:  Result = A >> B[3:0];
        endcase
    assign Zero = (Result == 16'd0);
endmodule
