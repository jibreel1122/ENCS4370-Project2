# Active-HDL macro: waveforms of the pipelined CPU.
# Start it with  .\core_test\activehdl\run.ps1 waves_pipe

design create core_sim "$PROJECT_ROOT/build/activehdl"
design open "$PROJECT_ROOT/build/activehdl/core_sim/core_sim.adf"
cd "$PROJECT_ROOT"
transcript to build/activehdl/console.log

# MODULES is rtl, or core_test/temp_modules while the real modules are missing.
echo MODULES $MODULES
alog -v2k -dbg -incdir rtl $MODULES/alu.v $MODULES/reg_file.v $MODULES/extend.v $MODULES/imem.v $MODULES/dmem.v
alog -v2k -dbg -incdir rtl rtl/pipeline/pipe_control.v rtl/pipeline/pipe_hazard.v rtl/pipeline/pipe_datapath.v rtl/pipeline/pipe_cpu.v
alog -v2k -dbg -incdir rtl +define+PIPELINE core_test/tb_hazard.v
asim +access +r tb_hazard

wave /tb_hazard/clk
wave /tb_hazard/dut/PC
wave /tb_hazard/dut/u_datapath/IFID_PC
wave /tb_hazard/dut/u_datapath/IFID_Valid
wave /tb_hazard/dut/u_datapath/IDEX_Valid
wave /tb_hazard/dut/u_datapath/EXMEM_Valid
wave /tb_hazard/dut/u_datapath/MEMWB_Valid
wave /tb_hazard/dut/Stall
wave /tb_hazard/dut/Kill1
wave /tb_hazard/dut/Kill2
wave /tb_hazard/dut/ForwardA
wave /tb_hazard/dut/ForwardB
wave /tb_hazard/dut/EX_RegWrite
wave /tb_hazard/dut/EX_RW
wave /tb_hazard/dut/MEM_MemWrite
wave /tb_hazard/dut/WB_RegWrite
wave /tb_hazard/dut/WB_RW
wave /tb_hazard/dut/u_datapath/MEMWB_Data
run -all

# Load-use stall. For the taken branches use Waveform > Zoom Range: 510ns 650ns
wavezoom -range 220ns 350ns
echo MACRO FINISHED
transcript to -off
