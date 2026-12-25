// tb_hazard.v - cycle-by-cycle view of the pipeline for the hazard programs (owner: Jibreel)
// For every program it prints which instruction (by address) is in each stage in every cycle and
// checks the number of cycles, stalls and cancelled instructions against values worked out by hand.
// The register and memory results of the same programs are checked in tb_core.v.
`timescale 1ns/1ps
`ifndef DIR
`define DIR "core_test/programs/"
`endif
module tb_hazard;
    reg clk, reset;
    wire [15:0] PCOut;
    wire InstrDone;
    integer errors, cycle, done, stalls, kill1, kill2, i;

    pipe_cpu dut (.clk(clk), .reset(reset), .PCOut(PCOut), .InstrDone(InstrDone));

    initial clk = 0;
    always #5 clk = ~clk;

    wire Stall = dut.Stall, Kill1 = dut.Kill1, Kill2 = dut.Kill2;

    // Address of the instruction in ID, EX, MEM and WB, for display only. -1 is a bubble.
    integer id, ex, mem, wb;
    always @(posedge clk)
        if (reset) begin id <= -1; ex <= -1; mem <= -1; wb <= -1; end
        else begin
            wb  <= mem;
            mem <= ex;
            ex  <= (Stall || Kill2) ? -1 : id;
            if (Kill1) id <= -1; else if (!Stall) id <= PCOut;
        end

    task show(input integer address);
        if (address < 0) $write("   -"); else $write("%4d", address);
    endtask

    task show_forward(input used, input [1:0] source);
        if (!used) $write("   -");
        else case (source)
            2'd0: $write(" reg"); 2'd1: $write("  EX"); 2'd2: $write(" MEM"); 2'd3: $write("  WB");
        endcase
    endtask

    task check(input [8*8-1:0] what, input integer actual, input integer expected);
        if (actual != expected) begin
            errors = errors + 1;
            $display("  FAIL %0s = %0d, expected %0d", what, actual, expected);
        end
    endtask

    task prepare(input [8*20-1:0] name);
        begin
            $display("\n=== %0s", name);
            reset = 1;
            repeat (2) @(posedge clk);
            #1;
            for (i = 0; i < 64; i = i + 1) begin dut.u_imem.mem[i] = 0; dut.u_dmem.mem[i] = 0; end
        end
    endtask

    // Runs until `count` instructions have completed.
    task run(input integer count, input integer want_cycles, input integer want_stalls,
             input integer want_kill1, input integer want_kill2);
        begin
            @(posedge clk); #1 reset = 0;
            cycle = 0; done = 0; stalls = 0; kill1 = 0; kill2 = 0;
            $display("cycle  IF  ID  EX MEM  WB   operand A,B from");
            while (done < count && cycle < 200) begin
                #8;
                cycle = cycle + 1;
                $write("%5d", cycle);
                show(PCOut); show(id); show(ex); show(mem); show(wb);
                $write("   ");
                show_forward(dut.UsesRs, dut.ForwardA); show_forward(dut.UsesRt, dut.ForwardB);
                if (Stall) $write("   Stall");
                if (Kill1) $write("   Kill1");
                if (Kill2) $write(" Kill2");
                $write("\n");
                if (InstrDone) done = done + 1;
                if (Stall) stalls = stalls + 1;
                if (Kill1 && !Kill2) kill1 = kill1 + 1;
                if (Kill2) kill2 = kill2 + 1;
                if (Stall && Kill1) begin errors = errors + 1; $display("  FAIL Stall and Kill1 together"); end
                if (InstrDone !== (wb >= 0)) begin errors = errors + 1; $display("  FAIL InstrDone"); end
                @(posedge clk); #1;
            end
            $display("%0d instructions, %0d cycles, %0d stalls, %0d jumps in ID, %0d taken branches or JR in EX",
                     done, cycle, stalls, kill1, kill2);
            check("cycles", cycle, want_cycles);   check("stalls", stalls, want_stalls);
            check("jumps", kill1, want_kill1);     check("taken", kill2, want_kill2);
        end
    endtask

    // Expected cycles = instructions + 4 + stalls + jumps + 2 * taken, counting only the jumps and
    // taken branches before the last counted instruction. The "jumps" column also contains the
    // two times "J 0" is in ID while that last instruction moves on to WB.
    initial begin
        errors = 0; reset = 1;
        if ($test$plusargs("vcd")) begin $dumpfile("build/tb_hazard.vcd"); $dumpvars(0, tb_hazard); end
        prepare("hazard_forward");
        $readmemb({`DIR, "hazard_forward.bin"}, dut.u_imem.mem, 0, 14);
        run(14, 18, 0, 2, 0);

        prepare("hazard_load_use");
        $readmemb({`DIR, "hazard_load_use.bin"}, dut.u_imem.mem, 0, 18);
        dut.u_dmem.mem[3] = 16'h0012; dut.u_dmem.mem[4] = 16'h0080; dut.u_dmem.mem[6] = 16'h0002;
        run(16, 25, 5, 2, 0);

        prepare("hazard_branch");
        $readmemb({`DIR, "hazard_branch.bin"}, dut.u_imem.mem, 0, 20);
        dut.u_dmem.mem[10] = 16'd18;
        run(12, 25, 1, 2, 4);              // includes the first J 0

        prepare("hazard_jump");
        $readmemb({`DIR, "hazard_jump.bin"}, dut.u_imem.mem, 0, 8);
        run(6, 15, 0, 5, 1);

        prepare("hazard_movz");
        $readmemb({`DIR, "hazard_movz.bin"}, dut.u_imem.mem, 0, 10);
        run(10, 14, 0, 2, 0);

        prepare("hazard_swap");
        $readmemb({`DIR, "hazard_swap.bin"}, dut.u_imem.mem, 0, 9);
        dut.u_dmem.mem[3] = 16'hAAAA; dut.u_dmem.mem[4] = 16'hBBBB; dut.u_dmem.mem[12] = 16'hCCCC;
        run(9, 15, 2, 2, 0);

        if (errors == 0) $display("\nRESULT: PASS  (6 hazard programs)");
        else             $display("\nRESULT: FAIL  (%0d errors)", errors);
        $finish;
    end
endmodule
