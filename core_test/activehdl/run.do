# Active-HDL macro: compiles both CPUs and runs the five testbenches of the core.
# Start it with  .\core_test\activehdl\run.ps1  (it sets PROJECT_ROOT and MODULES).

design create core_sim "$PROJECT_ROOT/build/activehdl"
design open "$PROJECT_ROOT/build/activehdl/core_sim/core_sim.adf"
cd "$PROJECT_ROOT"
transcript to build/activehdl/console.log

# MODULES is rtl, or core_test/temp_modules while the real modules are missing.
echo MODULES $MODULES
alog -v2k -dbg -incdir rtl $MODULES/alu.v $MODULES/reg_file.v $MODULES/extend.v $MODULES/imem.v $MODULES/dmem.v

# Multi-cycle CPU
alog -v2k -dbg -incdir rtl rtl/control.v rtl/datapath.v rtl/cpu.v
alog -v2k -dbg -incdir rtl core_test/tb_control.v core_test/tb_core.v
echo TEST multi_control
asim +access +r tb_control
run -all
endsim
echo TEST multi_core
asim +access +r tb_core
run -all
endsim

# Pipelined CPU (bonus)
alog -v2k -dbg -incdir rtl rtl/pipeline/pipe_control.v rtl/pipeline/pipe_hazard.v rtl/pipeline/pipe_datapath.v rtl/pipeline/pipe_cpu.v
alog -v2k -dbg -incdir rtl +define+PIPELINE core_test/tb_pipe_logic.v core_test/tb_core.v core_test/tb_hazard.v
echo TEST pipe_logic
asim +access +r tb_pipe_logic
run -all
endsim
echo TEST pipe_core
asim +access +r tb_core
run -all
endsim
echo TEST pipe_hazard
asim +access +r tb_hazard
run -all
endsim
echo MACRO FINISHED
transcript to -off
