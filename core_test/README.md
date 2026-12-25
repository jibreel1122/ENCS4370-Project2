# Core tests (Jibreel)

Tests of the CPU core only: control unit, datapath and top level. They are not the project's
unit tests (Sadeel) or its final test programs and regression (Waleed).

| File | Purpose |
|---|---|
| `run_tests.ps1` | runs everything, logs go to `results/` |
| `tb_control.v` | compares the Boolean equations with `control.v` for every opcode, state and flag value |
| `tb_core.v` | directed programs: value, next PC and cycle count of every executed instruction |
| `tb_trace.v`, `random_check.py` | random programs compared with an instruction-set model written from the specification |
| `asm.py`, `programs/` | small assembler, sources (`.asm`) and machine code (`.bin`) |
| `temp_modules/` | temporary stand-ins for the teammates' modules, used only while the real file is missing from `rtl/` |
