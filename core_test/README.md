# Core tests (Jibreel)

Tests of the CPU core only: control unit, datapath and top level. They are not the project's
unit tests (Sadeel) or its final test programs and regression (Waleed).

| File | Purpose |
|---|---|
| `run_tests.ps1` | runs all tests except `fault_check.py`, logs go to `results/` |
| `tb_control.v` | compares the Boolean equations with `control.v` for every opcode, state and flag value |
| `tb_core.v` | directed programs. Multi-cycle CPU: value, next PC and cycle count of every executed instruction. Pipelined CPU: value of the destination register of every instruction. Both: final memory words, and a reset in every cycle of a program with stores |
| `tb_hazard.v` | pipeline only: stage of every instruction in every cycle; expected cycles, stalls and cancelled instructions |
| `tb_pipe_logic.v` | pipeline only: compares the control and hazard equations with the RTL |
| `tb_trace.v`, `random_check.py` | random programs compared with an instruction-set model written from the specification |
| `fault_check.py` | puts 51 faults, one at a time, into a copy of the RTL and checks that the tests notice each one (takes about one minute) |
| `activehdl/` | runs the five testbenches and shows the waveforms in Active-HDL |
| `asm.py`, `programs/` | small assembler, sources (`.asm`) and machine code (`.bin`) |
| `temp_modules/` | temporary stand-ins for the teammates' modules, used only while the real file is missing from `rtl/` |
