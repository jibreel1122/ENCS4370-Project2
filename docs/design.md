# Processor design (Jibreel Bornat)

ENCS4370 Project 2: 16-bit multi-cycle RISC processor, with a five-stage pipelined version as the bonus.

This document covers the CPU core: datapath, control, integration and pipeline. The internal design and unit tests of `alu`, `reg_file` and `extend` are Sadeel's part. The memories and the final test programs are Waleed's part. Their ports are fixed in [interfaces.md](interfaces.md).

| Part | Files |
|---|---|
| Multi-cycle CPU (required) | `rtl/cpu.v`, `rtl/control.v`, `rtl/datapath.v`, `rtl/isa.vh` |
| Pipelined CPU (bonus) | `rtl/pipeline/pipe_cpu.v`, `pipe_control.v`, `pipe_hazard.v`, `pipe_datapath.v` |
| Diagrams (draw.io source and PNG) | `docs/diagrams/` |
| Tests of the core and their logs | `core_test/`, `core_test/results/` |

# Part 1: Multi-cycle processor

## 1.1 Top level

![CPU top level](diagrams/cpu_top.png)

`cpu.v` connects the control unit, the datapath and the two memories. The control unit decides what happens in each cycle. The datapath holds and moves the data. The control unit sees only the opcode and two status bits, `Zero` and `BZero`.

| Port | Direction | Meaning |
|---|---|---|
| `clk`, `reset` | in | clock; synchronous reset, active high |
| `PCOut` | out | current PC |
| `InstrDone` | out | 1 in the last cycle of every instruction (used by testbenches) |

## 1.2 Datapath

![Multi-cycle datapath and control](diagrams/datapath.png)

### Components

| Component | Description |
|---|---|
| PC (16 bits) | address of the current instruction; written when `PCWrite` = 1 |
| Instruction memory | combinational read at address PC |
| IR (16 bits) | holds the instruction while it executes; written when `IRWrite` = 1 |
| Register file | 8 registers of 16 bits, two read ports (RA, RB), one write port (RW, BusW); R0 is always 0 |
| `extend` | zero-extends Imm5; sign-extends Imm5, Off11 and the low byte of MDR |
| A, B | operands read from the register file; loaded in every cycle |
| ALU | 8 operations on 16-bit operands; `Zero` = 1 when the result is 0 |
| ALUOut | ALU result of the previous cycle; loaded in every cycle |
| Data memory | combinational read at address ALUOut; writes B at the clock edge when `MemWrite` = 1 and `reset` = 0 |
| MDR | word read from data memory; loaded in every cycle |
| `= 0 ?` | `BZero` = 1 when B is 0; the condition of MOVZ |

A, B, ALUOut and MDR need no write enable: each value is used in the cycle right after it is produced, or it is produced again. IR does not change until the next FETCH, so A and B read the same registers in every cycle of the instruction.

### Multiplexers

| Multiplexer | 0 | 1 | 2 |
|---|---|---|---|
| `PCSource`: next PC | ALU result (jump target) | ALUOut (PC + 1 or branch target) | A (JR) |
| `RBSrc`: register read on BusB | IR[4:2] (Rt of R-type) | IR[10:8] (Rt of I-type) | |
| `RegDst`: register written | IR[10:8] (Rd, or Rt of I-type) | R7 (JAL) | |
| `ExtOp`: immediate | zero_ext(Imm5) | sign_ext(Imm5) | sign_ext(Off11) |
| `ALUSrcA`: ALU operand A | PC | A | |
| `ALUSrcB`: ALU operand B | B | immediate | constant 1 |
| `MemtoReg`: write-back data | ALUOut | MDR | sign_ext(MDR[7:0]) |

### Register transfers

`←` takes effect at the clock edge that ends the cycle. All instructions start with the same two cycles.

| State | Used by | Register transfers |
|---|---|---|
| FETCH | all | IR ← IMem[PC]; ALUOut ← PC + 1 |
| DECODE | all | A ← Reg[IR[7:5]]; B ← Reg[Rt]; ALUOut ← PC + sign_ext(Imm5) |
| | all except J, JAL | PC ← ALUOut (PC + 1) |
| | J, JAL | PC ← PC + sign_ext(Off11) |
| | JAL | R7 ← ALUOut (PC + 1) |
| EXEC_R | R-type except JR | ALUOut ← A op B |
| EXEC_I | ADDI, ANDI, ORI | ALUOut ← A op immediate |
| ALU_WB | R-type except JR; ADDI, ANDI, ORI | Reg[IR[10:8]] ← ALUOut (MOVZ: only if B = 0) |
| ADDR | LW, LB, SW, SWAP | ALUOut ← A + sign_ext(Imm5) |
| MEM_READ | LW, LB, SWAP | MDR ← DMem[ALUOut]; ALUOut keeps the address |
| LOAD_WB | LW | Reg[Rt] ← MDR |
| | LB | Reg[Rt] ← sign_ext(MDR[7:0]) |
| MEM_WRITE | SW | DMem[ALUOut] ← B |
| SWAP_WB | SWAP | DMem[ALUOut] ← B; Reg[Rt] ← MDR |
| BRANCH | BEQ, BNE | if the condition is true: PC ← ALUOut (branch target) |
| JR_PC | JR | PC ← A |

In DECODE the sum PC + sign_ext(Imm5) is only useful for BEQ and BNE, which read it from ALUOut in BRANCH. For J and JAL the immediate is Off11, and the sum goes directly to the PC.

## 1.3 Control signals

| Signal | Bits | Effect |
|---|---|---|
| `PCWrite` | 1 | PC is loaded from the `PCSource` multiplexer |
| `PCSource` | 2 | selects the next PC |
| `IRWrite` | 1 | IR is loaded from instruction memory |
| `RBSrc` | 1 | selects the second register to read |
| `RegDst` | 1 | selects the register to write |
| `RegWrite` | 1 | register file is written |
| `MemtoReg` | 2 | selects the write-back data |
| `MemWrite` | 1 | data memory is written |
| `ALUSrcA`, `ALUSrcB` | 1, 2 | select the ALU operands |
| `ExtOp` | 2 | selects the immediate |
| `ALUOp` | 3 | ALU operation |

| ALUOp | 0 (000) | 1 (001) | 2 (010) | 3 (011) | 4 (100) | 5 (101) | 6 (110) | 7 (111) |
|---|---|---|---|---|---|---|---|---|
| Operation | ADD | SUB | AND | OR | XOR | NOR | SLL | SRL |

There is no `MemRead` signal because both memories are read combinationally. There is no instruction/data address multiplexer (`IorD` in the course slides) because the two memories are separate.

## 1.4 Control unit: finite state machine

![Control unit](diagrams/control_unit.png)

![FSM state diagram](diagrams/fsm.png)

### Steps and cycles of every instruction

| Instructions | Cycle 1 | Cycle 2 | Cycle 3 | Cycle 4 | Cycle 5 | Cycles |
|---|---|---|---|---|---|---|
| J, JAL | FETCH | DECODE | | | | **2** |
| JR | FETCH | DECODE | JR_PC | | | **3** |
| BEQ, BNE (taken or not) | FETCH | DECODE | BRANCH | | | **3** |
| ADD, SUB, AND, OR, XOR, NOR, SLL, SRL, CLR, MOVZ | FETCH | DECODE | EXEC_R | ALU_WB | | **4** |
| ADDI, ANDI, ORI | FETCH | DECODE | EXEC_I | ALU_WB | | **4** |
| SW | FETCH | DECODE | ADDR | MEM_WRITE | | **4** |
| LW, LB | FETCH | DECODE | ADDR | MEM_READ | LOAD_WB | **5** |
| SWAP | FETCH | DECODE | ADDR | MEM_READ | SWAP_WB | **5** |

These counts were measured in simulation (`core_test/results/multi_control.log` and `multi_core.log`).

An unused opcode has no effect: it takes FETCH and DECODE (2 cycles) and continues at PC + 1. The specification does not define this case.

### Truth table

One row per state and group of instructions with the same outputs. `RBSrc` depends only on the opcode: 1 for SW, SWAP, BEQ and BNE, otherwise 0. A value of 0 also appears where a signal is not used in that state.

| State | Instructions | Next state | PCWrite | PCSource | IRWrite | RegDst | RegWrite | MemtoReg | MemWrite | ALUSrcA | ALUSrcB | ExtOp | ALUOp |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FETCH (0) | all | DECODE | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 2 | 0 | ADD |
| DECODE (1) | J | FETCH | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 2 | ADD |
| DECODE (1) | JAL | FETCH | 1 | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 1 | 2 | ADD |
| DECODE (1) | unused opcodes | FETCH | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | ADD |
| DECODE (1) | LW, LB, SW, SWAP | ADDR | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | ADD |
| DECODE (1) | R-type except JR | EXEC_R | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | ADD |
| DECODE (1) | BEQ, BNE | BRANCH | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | ADD |
| DECODE (1) | ADDI, ANDI, ORI | EXEC_I | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | ADD |
| DECODE (1) | JR | JR_PC | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | ADD |
| ADDR (2) | LW, LB, SWAP | MEM_READ | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 | ADD |
| ADDR (2) | SW | MEM_WRITE | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 | ADD |
| MEM_READ (3) | LW, LB | LOAD_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 | ADD |
| MEM_READ (3) | SWAP | SWAP_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 | ADD |
| LOAD_WB (4) | LW | FETCH | 0 | 0 | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| LOAD_WB (4) | LB | FETCH | 0 | 0 | 0 | 0 | 1 | 2 | 0 | 0 | 0 | 0 | 0 |
| MEM_WRITE (5) | SW | FETCH | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 |
| EXEC_R (6) | ADD, MOVZ | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | ADD |
| EXEC_R (6) | SUB | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | SUB |
| EXEC_R (6) | AND, CLR | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | AND |
| EXEC_R (6) | OR | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | OR |
| EXEC_R (6) | XOR | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | XOR |
| EXEC_R (6) | NOR | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | NOR |
| EXEC_R (6) | SLL | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | SLL |
| EXEC_R (6) | SRL | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | SRL |
| ALU_WB (7) | R-type except JR and MOVZ; ADDI, ANDI, ORI | FETCH | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| ALU_WB (7) | MOVZ | FETCH | 0 | 0 | 0 | 0 | BZero | 0 | 0 | 0 | 0 | 0 | 0 |
| BRANCH (8) | BEQ | FETCH | Zero | 1 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | SUB |
| BRANCH (8) | BNE | FETCH | Zero' | 1 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | SUB |
| EXEC_I (9) | ANDI | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 0 | AND |
| EXEC_I (9) | ORI | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 0 | OR |
| EXEC_I (9) | ADDI | ALU_WB | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 | ADD |
| SWAP_WB (10) | SWAP | FETCH | 0 | 0 | 0 | 0 | 1 | 1 | 1 | 0 | 0 | 0 | 0 |
| JR_PC (11) | JR | FETCH | 1 | 2 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

### Boolean equations

A state or opcode name stands for its decoded signal: `DECODE` is 1 in state 1, `JAL` is 1 when the opcode is 1. `·` is AND, `+` is OR, `'` is NOT. State bits S3..S0 hold the state code; NS3..NS0 is the next state.

Opcode groups:

```text
RTYPE = ADD + SUB + AND + OR + XOR + NOR + SLL + SRL + CLR + MOVZ
ITYPE = ADDI + ANDI + ORI
MEM   = LW + LB + SW + SWAP
BR    = BEQ + BNE
JUMP  = J + JAL
```

Output signals:

```text
PCWrite     = DECODE + JR_PC + BRANCH·(BEQ·Zero + BNE·Zero')
PCSource[1] = JR_PC
PCSource[0] = DECODE·JUMP' + BRANCH
IRWrite     = FETCH
RBSrc       = SW + SWAP + BEQ + BNE
RegDst      = DECODE·JAL
RegWrite    = DECODE·JAL + LOAD_WB + SWAP_WB + ALU_WB·(MOVZ' + BZero)
MemtoReg[1] = LOAD_WB·LB
MemtoReg[0] = LOAD_WB·LW + SWAP_WB
MemWrite    = MEM_WRITE + SWAP_WB
ALUSrcA     = ADDR + MEM_READ + EXEC_R + EXEC_I + BRANCH
ALUSrcB[1]  = FETCH
ALUSrcB[0]  = DECODE + ADDR + MEM_READ + EXEC_I
ExtOp[1]    = DECODE·JUMP
ExtOp[0]    = DECODE·JUMP' + ADDR + MEM_READ + EXEC_I·ADDI
ALUOp[2]    = EXEC_R·(XOR + NOR + SLL + SRL)
ALUOp[1]    = EXEC_R·(AND + OR + SLL + SRL + CLR) + EXEC_I·(ANDI + ORI)
ALUOp[0]    = EXEC_R·(SUB + OR + NOR + SRL) + EXEC_I·ORI + BRANCH
```

Next state:

```text
NS3 = DECODE·(ITYPE + BR + JR) + MEM_READ·SWAP
NS2 = DECODE·RTYPE + ADDR·SW + MEM_READ·SWAP' + EXEC_R + EXEC_I
NS1 = DECODE·(MEM + RTYPE + JR) + ADDR·SW' + MEM_READ·SWAP + EXEC_R + EXEC_I
NS0 = FETCH + DECODE·(ITYPE + JR) + ADDR + EXEC_R + EXEC_I
```

`InstrDone` = NS3'·NS2'·NS1'·NS0' (the next state is FETCH).

`core_test/tb_control.v` compares these equations with `control.v` for all 32 opcodes in every state they reach, with every value of `Zero` and `BZero`.

### Control logic diagrams

![Output logic 1](diagrams/control_logic_outputs1.png)

![Output logic 2](diagrams/control_logic_outputs2.png)

![Next-state logic](diagrams/control_logic_next_state.png)

![Opcode groups](diagrams/control_logic_groups.png)

## 1.5 Design decisions

1. **PC + 1 is computed in FETCH but written in DECODE.** Branch and jump targets are relative to the address of the instruction itself, not to PC + 1. If FETCH changed the PC, the old value would need another register. Here PC still holds the instruction's address in DECODE, so the ALU can compute PC + offset, while PC + 1 waits in ALUOut.
2. **One ALU for everything.** It computes PC + 1 (FETCH), the branch or jump target (DECODE) and the operation (EXEC). No extra adders are needed.
3. **The branch target is computed for every instruction.** In DECODE the ALU is free. If the instruction is a branch, the target is ready in ALUOut one cycle later; otherwise it is ignored.
4. **J and JAL finish in DECODE.** The ALU result goes directly to the PC. JAL also writes ALUOut, which holds PC + 1, to R7 in the same cycle.
5. **`RegDst` is small.** Rd of the R-type and Rt of the I-type are both in bits [10:8], so the multiplexer chooses only between IR[10:8] and R7. For the same reason R-type and I-type share one write-back state, ALU_WB.
6. **CLR and MOVZ use existing ALU operations.** CLR is encoded with Rs = Rt = R0, so 0 AND 0 gives 0. MOVZ computes A + B: when the condition holds, B is 0 and the result is A. `RegWrite` is then equal to `BZero`.
7. **SWAP reads first and writes later.** MEM_READ saves the memory word in MDR. SWAP_WB writes B (the old register) to memory and MDR to the register at the same clock edge. Because both old values are already in B and MDR, it also works when Rt and Rs are the same register. The ALU settings of ADDR are kept in MEM_READ so that ALUOut still holds the address.
8. **All signals default to 0.** A state sets only what it needs, so no register or memory is written by accident and no latch is created.
9. **`reset` also blocks a store.** `dmem` has no reset input. Without the gate `MemWrite` AND NOT `reset` in `cpu.v`, a store that is in its memory cycle would still write at the reset edge. The pipelined CPU has the same gate in `pipe_cpu.v`.

# Part 2: Pipelined processor (bonus)

The pipelined CPU is separate: it has its own files and top level `pipe_cpu`, with the same ports. It uses the same `alu`, `reg_file`, `extend`, `imem` and `dmem` modules. The multi-cycle CPU is not changed.

## 2.1 Datapath

![Five-stage datapath](diagrams/pipeline_datapath.png)

| Stage | Work |
|---|---|
| IF | read the instruction at PC; compute PC + 1 |
| ID | decode; read registers; extend the immediate; forward newer values; compute PC + immediate; resolve J and JAL |
| EX | ALU operation or address; resolve BEQ, BNE and JR; check the MOVZ condition |
| MEM | read or write data memory; choose the write-back data |
| WB | write the register file |

| Pipeline register | Data | Control |
|---|---|---|
| IF/ID | PC, NPC (PC + 1), instruction | Valid |
| ID/EX | A, B, Imm, BTA (branch target), NPC, RW | ALUSrc, ALUOp, Link, Beq, Bne, Jr, Movz, MemRead, MemWrite, MemtoReg, RegWrite, Valid |
| EX/MEM | Result, B, RW | MemWrite, MemtoReg, RegWrite, Valid |
| MEM/WB | Data, RW | RegWrite, Valid |

`Valid` is 0 for a bubble or a cancelled instruction. It is only used for the output `InstrDone`.

## 2.2 Main control

The main control is combinational and is used once per instruction, in ID. The signals of the later stages move with the instruction.

| Instruction | RBSrc | RegDst | ExtOp | Jump | UsesRs | UsesRt | ALUSrc | ALUOp | Link | MemRead | MemWrite | MemtoReg | RegWrite |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ADD | 0 | 0 | 1 | 0 | 1 | 1 | 0 | ADD | 0 | 0 | 0 | 0 | 1 |
| SUB | 0 | 0 | 1 | 0 | 1 | 1 | 0 | SUB | 0 | 0 | 0 | 0 | 1 |
| AND | 0 | 0 | 1 | 0 | 1 | 1 | 0 | AND | 0 | 0 | 0 | 0 | 1 |
| OR | 0 | 0 | 1 | 0 | 1 | 1 | 0 | OR | 0 | 0 | 0 | 0 | 1 |
| XOR | 0 | 0 | 1 | 0 | 1 | 1 | 0 | XOR | 0 | 0 | 0 | 0 | 1 |
| NOR | 0 | 0 | 1 | 0 | 1 | 1 | 0 | NOR | 0 | 0 | 0 | 0 | 1 |
| SLL | 0 | 0 | 1 | 0 | 1 | 1 | 0 | SLL | 0 | 0 | 0 | 0 | 1 |
| SRL | 0 | 0 | 1 | 0 | 1 | 1 | 0 | SRL | 0 | 0 | 0 | 0 | 1 |
| CLR | 0 | 0 | 1 | 0 | 1 | 1 | 0 | AND | 0 | 0 | 0 | 0 | 1 |
| JR | 0 | 0 | 1 | 0 | 1 | 0 | 0 | ADD | 0 | 0 | 0 | 0 | 0 |
| MOVZ | 0 | 0 | 1 | 0 | 1 | 1 | 0 | ADD | 0 | 0 | 0 | 0 | 1 |
| ADDI | 0 | 0 | 1 | 0 | 1 | 0 | 1 | ADD | 0 | 0 | 0 | 0 | 1 |
| ANDI | 0 | 0 | 0 | 0 | 1 | 0 | 1 | AND | 0 | 0 | 0 | 0 | 1 |
| ORI | 0 | 0 | 0 | 0 | 1 | 0 | 1 | OR | 0 | 0 | 0 | 0 | 1 |
| LW | 0 | 0 | 1 | 0 | 1 | 0 | 1 | ADD | 0 | 1 | 0 | 1 | 1 |
| LB | 0 | 0 | 1 | 0 | 1 | 0 | 1 | ADD | 0 | 1 | 0 | 2 | 1 |
| SW | 1 | 0 | 1 | 0 | 1 | 1 | 1 | ADD | 0 | 0 | 1 | 0 | 0 |
| SWAP | 1 | 0 | 1 | 0 | 1 | 1 | 1 | ADD | 0 | 1 | 1 | 1 | 1 |
| BEQ | 1 | 0 | 1 | 0 | 1 | 1 | 0 | SUB | 0 | 0 | 0 | 0 | 0 |
| BNE | 1 | 0 | 1 | 0 | 1 | 1 | 0 | SUB | 0 | 0 | 0 | 0 | 0 |
| J | 0 | 0 | 2 | 1 | 0 | 0 | 0 | ADD | 0 | 0 | 0 | 0 | 0 |
| JAL | 0 | 1 | 2 | 1 | 0 | 0 | 0 | ADD | 1 | 0 | 0 | 0 | 1 |
| unused | 0 | 0 | 1 | 0 | 0 | 0 | 0 | ADD | 0 | 0 | 0 | 0 | 0 |

`Beq`, `Bne`, `Jr` and `Movz` are 1 only for their own instruction. An unused opcode sets every write and jump signal to 0.

```text
RBSrc       = SW + SWAP + BEQ + BNE
RegDst      = JAL
ExtOp[1]    = JUMP
ExtOp[0]    = JUMP'·ANDI'·ORI'
Jump        = J + JAL
UsesRs      = RTYPE + ITYPE + MEM + BR + JR
UsesRt      = RTYPE + SW + SWAP + BR
ALUSrc      = ITYPE + MEM
ALUOp[2]    = XOR + NOR + SLL + SRL
ALUOp[1]    = AND + ANDI + CLR + OR + ORI + SLL + SRL
ALUOp[0]    = SUB + BEQ + BNE + OR + ORI + NOR + SRL
Link        = JAL
MemRead     = LW + LB + SWAP
MemWrite    = SW + SWAP
MemtoReg[1] = LB
MemtoReg[0] = LW + SWAP
RegWrite    = RTYPE + ITYPE + LW + LB + SWAP + JAL
```

RTYPE, ITYPE, MEM, BR and JUMP are the opcode groups of section 1.4.

![Main control of the pipeline](diagrams/pipeline_control.png)

## 2.3 Data hazards

**Forwarding.** Two 4-input multiplexers in ID choose the newest value of each operand: from EX, MEM, WB or the register file. If several stages write the same register, the youngest instruction (EX first) wins. R0 is never forwarded. Forwarding from WB is needed because the register file is written at the end of the cycle.

**Load-use stall.** A load (LW, LB, SWAP) in EX does not have its data yet. If the instruction in ID needs it, the pipeline stalls one cycle: PC and IF/ID hold, and a bubble enters ID/EX. In the next cycle the value is forwarded from MEM. `UsesRs` and `UsesRt` prevent a false stall when bits of an immediate look like a register number.

**MOVZ.** Its condition is tested in EX. If B is not 0, `RegWrite` becomes 0 in that same stage, so the instruction neither writes nor forwards.

**SWAP.** It reads the old memory word during MEM and writes B at the clock edge that ends MEM, so one MEM cycle is enough.

![Match signals](diagrams/hazard_match.png)

![Forwarding, stall and PC control](diagrams/hazard_logic.png)

## 2.4 Control hazards

The pipeline predicts "not taken": it keeps fetching PC + 1.

| Instruction | Resolved in | Cancelled instructions | Lost cycles |
|---|---|---|---|
| J, JAL | ID | 1 (`Kill1`) | 1 |
| BEQ, BNE taken; JR | EX | 2 (`Kill1`, `Kill2`) | 2 |
| BEQ, BNE not taken | EX | 0 | 0 |

A cancelled instruction becomes a bubble: it writes nothing and cannot jump. When a taken branch is in EX and a jump is in ID, the branch wins because it is older.

```text
Taken       = EX_Beq·EX_Zero + EX_Bne·EX_Zero'
ForwardA[1] = EXA'·(MEMA + WBA)
ForwardA[0] = EXA + MEMA'·WBA
ForwardB[1] = EXB'·(MEMB + WBB)
ForwardB[0] = EXB + MEMB'·WBB
Stall       = EX_MemRead·(UsesRs·EXA + UsesRt·EXB)
Kill2       = Taken + EX_Jr
Kill1       = Taken + EX_Jr + Jump
PCSrc[1]    = Taken + EX_Jr
PCSrc[0]    = Taken + EX_Jr'·Jump
```

EXA means that the instruction in EX writes the register read as RA: `EX_RegWrite`·(`EX_RW` = `RA`)·(`RA` ≠ 0). EXB, MEMA, MEMB, WBA and WBB are the same for the other operand and stages.

## 2.5 Timing

![Pipeline timing](diagrams/pipeline_timing.png)

Clock cycles of a program = instructions + 4 + load-use stalls + jumps (J, JAL) + 2 × (taken branches and JR), counting only jumps and branches before the last counted instruction. Example: `hazard_load_use` runs 16 instructions with 5 stalls and ends at its first `J 0`, so it needs 16 + 4 + 5 = 25 cycles. (The log also lists the jumps of the final `J 0` loop, which come after the last counted instruction.) `random_check.py` compares this formula with the simulated cycle count of every random program.

## 2.6 Design decisions

1. **Forwarding to ID**, as in the course slides: branches, JR, stores and the ALU all take their operands from the same A and B registers.
2. **Branches in EX.** The ALU compares the two registers, so no extra comparator is needed. The cost is two cycles for a taken branch.
3. **One adder in ID** computes PC + immediate for both jumps and branches. The branch target is saved in ID/EX (BTA).
4. **NPC moves to EX** because JAL writes PC + 1 to R7.
5. **A stall and a cancel never happen together.** A stall needs a load in EX, and a cancel by EX needs a branch or JR in EX. J and JAL read no register, so they never stall.

# Part 3: Verification of the core

Run all tests with `.\core_test\run_tests.ps1`. Every log starts with the command used and says whether each shared module was the real one or a temporary stand-in.

| Test (log name) | What it does | Result |
|---|---|---|
| `multi_lint` | Verilator lint, all warnings on | PASS |
| `multi_control` | control equations against `control.v` | PASS (416 state/input combinations, 22 equations each) |
| `multi_core` | directed programs on the multi-cycle CPU | PASS (1204 checks) |
| `multi_random` | random programs against an instruction-set model | PASS 100 random programs, 120000 instructions, CPI 3.77 |
| `pipe_lint` | Verilator lint, all warnings on | PASS |
| `pipe_logic` | control and hazard equations against the RTL | PASS (262208 input combinations) |
| `pipe_core` | the same directed programs on the pipelined CPU | PASS (844 checks) |
| `pipe_hazard` | stages, stalls and cancelled instructions in every cycle | PASS (6 hazard programs) |
| `pipe_random` | the same random programs on the pipelined CPU | PASS 100 random programs, 120000 instructions, CPI 1.52 |

The random programs fill the whole instruction memory. An independent model in `random_check.py`, written from the specification, predicts every register write and memory write in order, and the total number of cycles. All of these are compared on both CPUs. The PC after each instruction is compared on the multi-cycle CPU only, because the pipeline overlaps instructions. The CPI values show the gain of the pipeline on these programs, in which 34% of the executed instructions are branches or jumps.

**Test programs of the core** (`core_test/programs`):

| Program | What it checks |
|---|---|
| `r_type` | all R-type instructions except JR; shifts by 0, 3, 15; both MOVZ outcomes; writes to R0 |
| `immediate` | ADDI sign-extends, ANDI and ORI zero-extend; largest and smallest immediates |
| `memory` | LW, LB (positive and negative byte), SW, SWAP; negative offsets; Rt = Rs; R0 as Rt |
| `control_flow` | BEQ and BNE taken and not taken, forward and backward; J; JAL; JR |
| `encoding` | the five encoding examples of Section 4.4 of the specification, as raw words |
| `offset_limits` (in `tb_core.v`) | offsets +1023, -1024, +15 and -16 |
| `unused_opcodes` | the ten undefined opcodes change nothing |
| `reset` (in `tb_core.v`) | reset after 0 to 25 cycles of a program with SW and SWAP: no store at the reset edge, and a correct restart |
| `hazard_*` | six programs: forwarding, load-use, branch, jump, MOVZ and SWAP |

On the multi-cycle CPU the testbench checks the register result, the next PC and the cycle count of every executed instruction. On the pipelined CPU it checks the register results and the final memory, and `tb_hazard` checks the cycles. The expected value of each instruction is written next to it in the `.asm` file.

**Fault check** (run separately with `python core_test/fault_check.py`). It puts one fault at a time into a copy of the RTL. The tests detected 51 of 51 faults (`results/fault_check.log`), so they do fail when the design is wrong.

**Active-HDL.** The five testbenches (`tb_control`, `tb_core` on both CPUs, `tb_pipe_logic`, `tb_hazard`) were also run in Active-HDL 17 Student Edition with `core_test/activehdl/run.do`. All pass, and all 620 lines that they print (register values, PC, cycle counts, pipeline stages) are the same as in Icarus Verilog (`results/activehdl.log`).

**Instructions verified on both CPUs with the temporary modules:** ADD, SUB, AND, OR, XOR, NOR, SLL, SRL, CLR, JR, MOVZ, ADDI, ANDI, ORI, LW, LB, SW, SWAP, BEQ, BNE, J, JAL (22 of 22).

## Waveforms

These images are from Active-HDL 17 Student Edition (`tb_core` and `tb_hazard`). To see them again, run `.\core_test\activehdl\run.ps1 waves_multi` or `waves_pipe`. All values are in hexadecimal, so state A is state 10 and state B is state 11.

**Multi-cycle: SW, LW and SWAP** (`memory` program, instructions 9 to 11). `SW R4, -2(R1)` writes B = 3333 to address 000E in state 5. `LW R6, 1(R1)` writes MDR = 2222 to R6 in state 4. `SWAP R6, 0(R1)` has `RegWrite` and `MemWrite` active together in state 10: FF7F goes to R6 and 2222 goes to address 0010.

![Multi-cycle SW, LW, SWAP](waveforms/multi_sw_lw_swap.png)

**Multi-cycle: J, JAL and JR** (`control_flow` program). `JAL` at address 000D writes R7 = 000E and jumps to 000B in state 1. `JR R7` at 000C returns to 000E in state 11.

![Multi-cycle J, JAL, JR](waveforms/multi_jal_jr.png)

**Pipeline: load-use stall** (`hazard_load_use` program). At 255 ns `LW R1` is in EX and `ADD R2, R1, R1` is in ID, so `Stall` = 1. PC and IF/ID hold, and a bubble enters EX (`IDEX_Valid` = 0). In the next cycle both operands are forwarded from MEM (`ForwardA` = `ForwardB` = 2).

![Pipeline load-use stall](waveforms/pipe_load_use.png)

**Pipeline: taken branches** (`hazard_branch` program). At 555 ns the taken `BEQ` is in EX, so `Kill1` = `Kill2` = 1. IF/ID and ID/EX are then empty and PC becomes 0005. At 595 ns the same happens for `BNE` while `JAL` is in ID: the jump is cancelled and PC becomes 0009. The small red marks at 625 ns are zero-width glitches: a branch that is not taken enters EX and the logic settles at the same simulation time, before any clock edge.

![Pipeline taken branches](waveforms/pipe_branch_flush.png)

## Limitations

- These results use temporary versions of `alu`, `reg_file`, `extend`, `imem` and `dmem` (`core_test/temp_modules`). The final regression must be repeated with Sadeel's and Waleed's modules.
- Waleed's `tb_cpu.v`, final assembly programs, coverage checklist and waveforms are not part of this document.
- The design was simulated and checked with a lint tool, which also reports unintended latches. It was not run on an FPGA and no clock frequency was measured.
- The random programs and the fault check ran only in Icarus Verilog, because the Active-HDL Student Edition simulates only inside its window.

## References

1. ENCS4370 Project 2 specification, Fall 2026/2027.
2. Course slides, "Multicycle Implementation" (M. Mudawar, KFUPM): datapath with control (slide 19), FSM and control tables (slides 21 and 22).
3. Course slides, "Pipelined Processor Design": pipeline control (page 40), hazard detection, forwarding and stall (page 72), pipelined jump and branch (page 82), PC control (page 83).
