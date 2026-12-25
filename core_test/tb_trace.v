// tb_trace.v - runs one program and writes a trace of everything it changes (owner: Jibreel)
// core_test/random_check.py compares the trace with an independent model of the instruction set.
//   +prog=FILE +data=FILE +trace=FILE +count=N    (N = instructions to complete)
// Trace lines:  R reg value     register write
//               M address value memory write
//               P pc            PC after an instruction (multi-cycle CPU only)
//               C cycles        clock cycles used when the N-th instruction completed
`timescale 1ns/1ps
module tb_trace;
    reg clk, reset;
    wire [15:0] PCOut;
    wire InstrDone;
    reg [8*128-1:0] prog, data, trace;
    integer f, count, done, cycles;
    reg completing;                                  // InstrDone just before the clock edge

`ifdef PIPELINE
    pipe_cpu dut (.clk(clk), .reset(reset), .PCOut(PCOut), .InstrDone(InstrDone));
`else
    cpu      dut (.clk(clk), .reset(reset), .PCOut(PCOut), .InstrDone(InstrDone));
`endif

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        reset = 1; done = 0; cycles = 0;
        if (!$value$plusargs("prog=%s", prog) || !$value$plusargs("data=%s", data) ||
            !$value$plusargs("trace=%s", trace) || !$value$plusargs("count=%d", count)) begin
            $display("missing plusargs"); $finish;
        end
        f = $fopen(trace, "w");
        #1 $readmemh(prog, dut.u_imem.mem);
        $readmemh(data, dut.u_dmem.mem);
        repeat (2) @(posedge clk);
        #1 reset = 0;
        while (done < count) begin
            #8;                                      // just before the rising edge
            cycles = cycles + 1;
            if (dut.u_datapath.u_reg_file.RegWrite && dut.u_datapath.u_reg_file.RW != 0)
                $fdisplay(f, "R %0d %h", dut.u_datapath.u_reg_file.RW, dut.u_datapath.u_reg_file.BusW);
            if (dut.u_dmem.MemWrite)
                $fdisplay(f, "M %h %h", dut.u_dmem.Address, dut.u_dmem.DataIn);
            completing = InstrDone;
            if (completing) done = done + 1;
            if (completing && done == count) $fdisplay(f, "C %0d", cycles);
            @(posedge clk); #1;
`ifndef PIPELINE
            if (completing) $fdisplay(f, "P %h", PCOut);
`endif
        end
        $fclose(f);
        $finish;
    end
endmodule
