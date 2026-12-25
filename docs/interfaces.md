# Shared interfaces

ENCS4370 Project 2. Owner of this file: Jibreel Bornat.
Sadeel and Waleed can build and test their modules from this file alone.
Changing a name, width or timing rule here needs agreement from all three members.

## 1. Rules for every module

| Rule | Value |
|---|---|
| Language | Verilog-2001, one module per file, file name = module name |
| Word, instruction and address width | 16 bits |
| Addressing | Word addresses. Address 1 is the second 16-bit word. No byte conversion. |
| Clock | `clk`, rising edge only |
| Reset | `reset`, active high, **synchronous** (acts on a rising clock edge) |
| Clocked assignments | Non-blocking (`<=`). A blocking `=` in a memory or register file causes simulation races with the CPU. |
| Shared constants | `` `include "isa.vh" `` (opcodes and ALU operation codes) |

Names must match exactly, including upper and lower case.

## 2. Module ports

### `alu` - Sadeel (`rtl/alu.v`), combinational

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `A` | in | 16 | First operand |
| `B` | in | 16 | Second operand; shift amount is `B[3:0]` |
| `ALUOp` | in | 3 | Operation, see below |
| `Result` | out | 16 | Result, wraps to 16 bits |
| `Zero` | out | 1 | 1 when `Result` is 0 |

| `ALUOp` | Name in `isa.vh` | Result |
|---|---|---|
| 000 | `ALU_ADD` | A + B |
| 001 | `ALU_SUB` | A - B |
| 010 | `ALU_AND` | A & B |
| 011 | `ALU_OR` | A \| B |
| 100 | `ALU_XOR` | A ^ B |
| 101 | `ALU_NOR` | ~(A \| B) |
| 110 | `ALU_SLL` | A << B[3:0] |
| 111 | `ALU_SRL` | A >> B[3:0] (logical) |

### `reg_file` - Sadeel (`rtl/reg_file.v`)

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk`, `reset` | in | 1 | Reset clears all registers |
| `RA`, `RB` | in | 3 | Read addresses |
| `BusA`, `BusB` | out | 16 | Read values, combinational |
| `RegWrite` | in | 1 | Write enable |
| `RW` | in | 3 | Write address |
| `BusW` | in | 16 | Write data, stored on the rising edge |

- R0 always reads 0 and writes to R0 are ignored.
- A read of a register that is being written returns the **old** value until the clock edge. Do not add internal forwarding.
- Storage array name: `reg [15:0] regs [0:7]` (testbenches read `regs[n]`).

### `extend` - Sadeel (`rtl/extend.v`), combinational

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `Imm5` | in | 5 | I-type immediate |
| `Off11` | in | 11 | J-type offset |
| `Byte` | in | 8 | Low byte of a memory word |
| `ImmSign` | out | 16 | `Imm5` sign-extended |
| `ImmZero` | out | 16 | `Imm5` zero-extended |
| `OffSign` | out | 16 | `Off11` sign-extended |
| `ByteSign` | out | 16 | `Byte` sign-extended |

### `imem` - Waleed (`rtl/imem.v`), combinational read

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `Address` | in | 16 | Word address |
| `Instruction` | out | 16 | `mem[Address]` |

- Storage array name and depth: `reg [15:0] mem [0:65535]`.
- All words start at `16'h0000`. The testbench then loads a program with `$readmemb("program.bin", <cpu>.u_imem.mem)`.

### `dmem` - Waleed (`rtl/dmem.v`)

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | Clock |
| `MemWrite` | in | 1 | Write enable |
| `Address` | in | 16 | Word address |
| `DataIn` | in | 16 | Write data, stored on the rising edge |
| `DataOut` | out | 16 | `mem[Address]`, combinational |

- Storage array name and depth: `reg [15:0] mem [0:65535]`. All words start at `16'h0000`. `reset` does not clear it, and the CPU never writes to it while `reset` is 1.
- `DataOut` shows the **old** word until the clock edge. The pipelined SWAP reads and writes the same word in one cycle and depends on this.

### `cpu` - Jibreel (`rtl/cpu.v`), the multi-cycle processor with its memories

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk`, `reset` | in | 1 | Clock and synchronous reset |
| `PCOut` | out | 16 | Current PC |
| `InstrDone` | out | 1 | 1 during the last cycle of an instruction |

### `pipe_cpu` - Jibreel (`rtl/pipeline/pipe_cpu.v`), the pipelined bonus

Same four ports. `PCOut` is the address being **fetched**, and `InstrDone` is 1 while a real instruction (not a bubble) is in Write Back.

## 3. Test access

These paths are stable for both processors (`dut` is the instance name in the testbench).

| Item | Path |
|---|---|
| PC | `dut.PCOut` |
| Register n | `dut.u_datapath.u_reg_file.regs[n]` |
| Data memory word | `dut.u_dmem.mem[address]` |
| Instruction memory word | `dut.u_imem.mem[address]` |
| Instruction completion | `dut.InstrDone` |

**When to check.** Check just after the rising edge that ends the cycle in which `InstrDone` is 1, for example `@(posedge clk); #1;`.

| Item | `cpu` | `pipe_cpu` |
|---|---|---|
| Registers | results of this instruction and all earlier ones | the same |
| Data memory | results of this instruction and all earlier ones | may already contain the store of the next instruction, which is one stage ahead |
| `PCOut` | address of the next instruction (it can change earlier, during the instruction) | address being fetched, not the next instruction to finish |

**Running a program.**
1. Hold `reset = 1`, load the program (and data, if any), and wait for at least one rising edge.
2. Drop `reset` away from the rising edge. Execution starts at address 0.
3. End every program with `J 0` (`1100100000000000`). The offset is relative to the instruction itself, so it loops in place and the final state stays stable.

## 4. Machine-code file format

One instruction per line, 16 binary digits, address 0 first. Comments start with `//`:

```
0110101100101000   // 0: ADD R3, R1, R2
```

The ISA has no HALT or NOP. An unused opcode (such as the all-zero word) changes nothing and continues at PC + 1.

## 5. Reminders from the specification

- Branch and jump targets are relative to the address of the branch or jump **itself**, not to PC + 1.
- R-type `Rt` is in bits [4:2]. I-type `Rt` is in bits [10:8], the same place as R-type `Rd`.
- `ANDI` and `ORI` zero-extend the immediate. Everything else sign-extends it.
