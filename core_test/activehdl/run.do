# Active-HDL macro: compiles both CPUs, runs the directed tests and shows the waveforms.
# NOT YET TESTED in Active-HDL (see README.md in this folder).
# Set root to the project folder, use / and no spaces in the path, then in the console:  do <root>/core_test/activehdl/run.do

set root C:/ENCS4370-Project2
set mods $root/core_test/temp_modules

design create -a core_sim $root/build
cd $root

# Change $mods to $root/rtl when the real modules are there.
alog -v2k -dbg -incdir $root/rtl $mods/alu.v $mods/reg_file.v $mods/extend.v $mods/imem.v $mods/dmem.v
alog -v2k -dbg -incdir $root/rtl $root/rtl/control.v $root/rtl/datapath.v $root/rtl/cpu.v $root/core_test/tb_core.v

# Multi-cycle CPU
asim +access +r tb_core
wave
wave /tb_core/clk /tb_core/reset /tb_core/PCOut /tb_core/InstrDone
wave /tb_core/dut/u_control/state
wave /tb_core/dut/u_datapath/IR /tb_core/dut/u_datapath/A /tb_core/dut/u_datapath/B
wave /tb_core/dut/u_datapath/ALUOut /tb_core/dut/u_datapath/MDR /tb_core/dut/u_datapath/BusW
wave /tb_core/dut/RegWrite /tb_core/dut/MemWrite /tb_core/dut/PCWrite
run -all
endsim

# Pipelined CPU (bonus)
alog -v2k -dbg -incdir $root/rtl $root/rtl/pipeline/pipe_control.v $root/rtl/pipeline/pipe_hazard.v $root/rtl/pipeline/pipe_datapath.v $root/rtl/pipeline/pipe_cpu.v
alog -v2k -dbg -incdir $root/rtl +define+PIPELINE $root/core_test/tb_hazard.v
asim +access +r tb_hazard
wave
wave /tb_hazard/clk /tb_hazard/reset /tb_hazard/PCOut /tb_hazard/InstrDone
wave /tb_hazard/dut/u_datapath/*
run -all
endsim
