# ENCS4370 Project 2 - 16-bit multi-cycle RISC processor

Fall 2026/2027. Required: multi-cycle processor. Bonus: five-stage pipelined processor.

| Folder | Contents | Owner |
|---|---|---|
| `rtl/` | `cpu.v`, `control.v`, `datapath.v`, `isa.vh` | Jibreel |
| `rtl/pipeline/` | pipelined CPU (bonus) | Jibreel |
| `rtl/` (not delivered yet) | `alu.v`, `reg_file.v`, `extend.v` | Sadeel |
| `rtl/` (not delivered yet) | `imem.v`, `dmem.v` | Waleed |
| `docs/interfaces.md` | ports and rules that all modules follow | Jibreel |
| `docs/design.md` | design document of the CPU core | Jibreel |
| `docs/diagrams/` | draw.io sources and exported images | Jibreel |
| `docs/waveforms/` | Active-HDL waveform images of the core tests | Jibreel |
| `docs/discussion_notes.md` | questions and short answers for the discussion | Jibreel |
| `core_test/` | tests of the CPU core, with logs in `results/` | Jibreel |
| `tools/` | sets up and checks the simulation tools | |

## Status

The CPU core (both versions) is finished and tested with **temporary stand-ins** for the five missing modules (`core_test/temp_modules`). The core tests pass in Icarus Verilog and in Active-HDL 17 Student Edition. The final integration and regression are **not done**.

Still needed for the submission:

- `alu.v`, `reg_file.v`, `extend.v` with their testbenches and report part (Sadeel)
- `imem.v`, `dmem.v`, `tb_mem.v`, `tb_cpu.v`, final programs, expected outputs, coverage checklist and waveforms (Waleed)
- the final regression with these files, in Icarus Verilog and in Active-HDL
- the final report (Sections 7.1 and 7.2) with the actual contribution of each member, and the ZIP file

## Run the core tests

In PowerShell, from the project folder:

```powershell
.\core_test\run_tests.ps1
```

When a teammate's file is added to `rtl/`, the script uses it instead of the stand-in. The start of the output and of every log shows which modules were used.

To run the tests in Active-HDL and see the waveforms, follow `core_test/activehdl/README.md`.
