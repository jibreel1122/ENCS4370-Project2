# Running the core in Active-HDL

**Status: run on 25 December 2026** in Active-HDL 17 Student Edition (build 17.0.292), with the temporary stand-ins for the teammates' modules. All five testbenches pass, and every line that they print is the same as in the Icarus logs. The summary and the console output are in `core_test/results/activehdl.log`.

Close Active-HDL first. Then, in PowerShell, from the project folder:

```powershell
.\core_test\activehdl\run.ps1
```

Press OK on the message about educational use. When the console shows `MACRO FINISHED`, save the log and compare it with the Icarus logs:

```powershell
python core_test/activehdl/save_log.py
```

| File | Purpose |
|---|---|
| `run.ps1` | starts Active-HDL with one of the macros below; uses the real modules when all five are in `rtl/`, otherwise the stand-ins |
| `run.do` | compiles both CPUs and runs `tb_control`, `tb_core`, `tb_pipe_logic`, `tb_core` (pipeline) and `tb_hazard` |
| `waves_multi.do` | waveforms of the multi-cycle CPU: `.\core_test\activehdl\run.ps1 waves_multi` |
| `waves_pipe.do` | waveforms of the pipelined CPU: `.\core_test\activehdl\run.ps1 waves_pipe` |
| `save_log.py` | saves the console output and compares it with the Icarus logs |

Each waveform macro opens all signals of the images in `docs/waveforms`; close the side panels or enlarge the window to see all of them. It zooms to the first of its two images. For the second one, use Waveform > Zoom Range with the times written at the end of the macro.

The warning `ELBREAD_0049` (no time unit in the design files) is harmless: the design files contain no delays.
The random programs and the fault check run only in Icarus Verilog, because they need hundreds of simulations started from a script and the Student Edition simulates only inside its window.
