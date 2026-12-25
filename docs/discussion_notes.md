# Discussion notes: CPU core

Short answers to likely questions. Details and tables are in [design.md](design.md).

## Multi-cycle processor

**Why multi-cycle?** One ALU is reused in different cycles, and each instruction takes only the steps it needs (2 to 5 cycles). In a single-cycle CPU the slowest instruction sets the clock for all of them.

**What are IR, A, B, ALUOut and MDR for?** They keep a value from one cycle to the next. IR keeps the instruction for its whole execution. The other four are loaded in every cycle and used in the cycle after.

**Follow `ADD R3, R1, R2`.**
1. FETCH: IR ← memory[PC], ALUOut ← PC + 1.
2. DECODE: A ← R1, B ← R2, PC ← ALUOut.
3. EXEC_R: ALUOut ← A + B.
4. ALU_WB: R3 ← ALUOut.

**Follow `SWAP R6, 0(R1)`.**
1. FETCH and DECODE as above, with B ← R6 because `RBSrc` = 1.
2. ADDR: ALUOut ← A + 0.
3. MEM_READ: MDR ← memory[ALUOut]. The ALU repeats the addition, so ALUOut keeps the address.
4. SWAP_WB: memory[ALUOut] ← B and R6 ← MDR at the same clock edge.

**Why is the PC not updated in FETCH, as in the course slides?** Our branch target is PC + offset, where PC is the address of the branch itself. In DECODE the PC still has that address, so the ALU can compute the target directly.

**Where does PC + 1 go?** It is computed in FETCH, waits in ALUOut, and is written to the PC in DECODE. JAL also writes it to R7.

**Why does a branch write the PC twice?** DECODE writes PC + 1. If the condition is true, BRANCH writes the target over it. The target is ready in ALUOut because the ALU computed it in DECODE.

**How is a branch decided?** The ALU subtracts B from A. `Zero` = 1 means equal. BEQ writes the PC when `Zero` = 1, BNE when `Zero` = 0.

**Why is there no `IorD` and no `MemRead`?** Instruction and data memory are separate, so no address multiplexer is needed. Both are read combinationally, so reading needs no enable.

**How does CLR work?** Its Rs and Rt fields are 0, so the ALU computes R0 AND R0 = 0.

**How does MOVZ work?** The ALU computes A + B. MOVZ writes only when B = 0, and then A + B = A. If B is not 0, `RegWrite` stays 0. It takes 4 cycles in both cases.

**Why does JR need three cycles and J only two?** The JR target is a register, and A holds it only after DECODE. The J target is computed from PC and IR during DECODE.

**Is the FSM Moore or Mealy?** Mostly Moore: outputs depend on the state and the opcode in IR. Only `PCWrite` in BRANCH and `RegWrite` in ALU_WB also depend on `Zero` or `BZero`.

**What protects R0?** The register file: R0 always reads 0 and a write to it is ignored.

**What does an unused opcode do?** Nothing. It takes 2 cycles and the CPU continues at PC + 1. This is our choice; the specification does not define it.

**What does `reset` do?** At the rising edge it clears the PC, the registers and the FSM state. It does not clear data memory, but it blocks a store: `dmem` gets `MemWrite` AND NOT `reset`. Without this gate, a store in its memory cycle would still write at the reset edge.

## Pipelined processor

**Is it faster?** On our random programs it needs 1.52 cycles per instruction, against 3.77 for the multi-cycle CPU. We did not measure the clock period, so we make no claim about real speed.

**Which hazards does it handle, and how?**

| Hazard | Solution | Lost cycles |
|---|---|---|
| Register needed before it is written | forwarding from EX, MEM or WB to ID | 0 |
| Load followed at once by a user of the value | stall, then forward from MEM | 1 |
| J, JAL | cancel one fetched instruction | 1 |
| Taken BEQ or BNE, and JR | cancel two fetched instructions | 2 |
| Same memory for instructions and data | does not happen, the memories are separate | 0 |

**Why does forwarding not remove the load-use stall?** The loaded word appears at the end of MEM. The next instruction would need it one cycle earlier.

**Why does EX have priority over MEM and WB?** The instruction in EX is the most recent one, so its value is the correct one.

**Why forward from WB?** The register file is written at the clock edge that ends WB. An instruction that reads in ID in the same cycle would still see the old value.

**How is an instruction cancelled?** Its pipeline register is cleared, so all its write and jump signals are 0.

**What if a taken branch is in EX and a jump is in ID?** The branch is older. It wins, and the jump is cancelled.

**How can SWAP read and write memory in one cycle?** The read is combinational and shows the old word during the cycle. The write happens at the clock edge that ends it.

## Verification

**How do you know it works?** Four different checks: directed programs with expected values, a cycle-by-cycle pipeline table, the control equations against the RTL, and random programs against a model written from the specification. We also put 51 faults into copies of the design, and the tests caught all of them.

**Which simulators did you use?** Active-HDL 17 Student Edition and Icarus Verilog. The five testbenches print exactly the same lines in both. The random programs and the fault check ran only in Icarus, because they need hundreds of simulations started from a script.

**What are the small red marks on Kill1 and Kill2 in the branch waveform?** Active-HDL marks a zero-width glitch in red. At 625 ns a BEQ that is not taken enters EX: `EX_Beq` is already 1 while the ALU's `Zero` still has its old value. The logic settles at the same simulation time, long before the next clock edge, so no register sees it.

**What is not finished?** The results use temporary stand-ins for the ALU, register file, extension unit and memories. The final regression must be repeated with Sadeel's and Waleed's modules, in Icarus and in Active-HDL.
