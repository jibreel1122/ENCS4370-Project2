# Active-HDL macro: waveforms of the multi-cycle CPU.
# Start it with  .\core_test\activehdl\run.ps1 waves_multi

design create core_sim "$PROJECT_ROOT/build/activehdl"
design open "$PROJECT_ROOT/build/activehdl/core_sim/core_sim.adf"
cd "$PROJECT_ROOT"
transcript to build/activehdl/console.log

# MODULES is rtl, or core_test/temp_modules while the real modules are missing.
echo MODULES $MODULES
alog -v2k -dbg -incdir rtl $MODULES/alu.v $MODULES/reg_file.v $MODULES/extend.v $MODULES/imem.v $MODULES/dmem.v
alog -v2k -dbg -incdir rtl rtl/control.v rtl/datapath.v rtl/cpu.v core_test/tb_core.v
asim +access +r tb_core

wave /tb_core/clk
wave /tb_core/dut/u_control/state
wave /tb_core/dut/PC
wave /tb_core/dut/u_datapath/IR
wave /tb_core/dut/u_datapath/A
wave /tb_core/dut/u_datapath/B
wave /tb_core/dut/u_datapath/ALUOut
wave /tb_core/dut/u_datapath/MDR
wave /tb_core/dut/PCWrite
wave /tb_core/dut/IRWrite
wave /tb_core/dut/RegWrite
wave /tb_core/dut/u_datapath/RW
wave /tb_core/dut/u_datapath/BusW
wave /tb_core/dut/MemWrite
wave /tb_core/InstrDone
run -all

# SW, LW and SWAP. For J, JAL and JR use Waveform > Zoom Range: 2980ns 3110ns
wavezoom -range 1960ns 2122ns
echo MACRO FINISHED
transcript to -off
