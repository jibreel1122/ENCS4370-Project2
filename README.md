# ENCS4370 Project 2 - 16-bit multi-cycle RISC processor

Fall 2026/2027. Required: multi-cycle processor. Bonus: five-stage pipelined processor.

| Path | Contents |
|---|---|
| `rtl/` | multi-cycle CPU: `cpu.v`, `control.v`, `datapath.v`, `isa.vh`. The modules of Sadeel and Waleed also go here |
| `rtl/pipeline/` | pipelined CPU (bonus) |
| `docs/interfaces.md` | ports and rules that all modules follow. **Sadeel and Waleed: start here** |
| `docs/design.docx` | design and verification of the CPU core, for the final report |
| `docs/diagrams/` | editable draw.io diagrams. After a change, export the diagram and replace the picture in `design.docx` |
| `docs/discussion_notes.md` | questions and short answers for the discussion |
| `core_test/` | tests of the CPU core |

## Status

The CPU core (both versions) is finished and tested in Active-HDL 17 and Icarus Verilog with **temporary stand-ins** for the five missing modules. The final integration and regression are **not done**.

Still needed for the submission:

| Owner | Files |
|---|---|
| Sadeel | `rtl/alu.v`, `rtl/reg_file.v`, `rtl/extend.v`, their testbenches and report part |
| Waleed | `rtl/imem.v`, `rtl/dmem.v`, `tb_mem.v`, `tb_cpu.v`, final programs (`.asm` and `.bin`), expected outputs, coverage checklist, waveforms and report part |
| Jibreel, after these | final regression, final report with the contribution of each member, ZIP file |

`core_test/temp_modules/` is not part of the submission. Delete it when all five real modules are in `rtl/`.

## Tests of the CPU core

In PowerShell, from the project folder:

```powershell
.\core_test\run_tests.ps1
```

This runs all tests in Icarus Verilog and writes the logs to `core_test/results`. A real module in `rtl/` is used instead of its stand-in as soon as it exists; the start of every log shows which ones were used.

For Active-HDL, close the program first, then run the line below and press OK on the message about educational use. It uses the real modules when all five are there.

```powershell
.\core_test\activehdl\run.ps1
```

When the console shows `MACRO FINISHED`, save the log and compare it with the Icarus logs:

```powershell
python core_test/activehdl/save_log.py
```

To see the waveforms, use `run.ps1 waves_multi` or `run.ps1 waves_pipe`. The second time range is written at the end of each macro (Waveform > Zoom Range). The warning `ELBREAD_0049` is harmless: the design files contain no delays.

| File in `core_test/` | Purpose |
|---|---|
| `tb_control.v` | compares the Boolean equations with `control.v` for every opcode, state and flag value |
| `tb_core.v` | directed programs on both CPUs: registers, memory, PC, cycle counts and reset |
| `tb_hazard.v` | pipeline: stage of every instruction in every cycle, stalls and cancelled instructions |
| `tb_pipe_logic.v` | pipeline: compares the control and hazard equations with the RTL |
| `tb_trace.v`, `random_check.py` | random programs compared with a model written from the specification |
| `programs/`, `asm.py` | test programs (`.asm`), machine code (`.bin`) and the small assembler that converts them |
