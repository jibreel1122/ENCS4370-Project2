// tb_core.v - directed self-checking tests of the CPU core (owner: Jibreel)
// Every executed instruction has one line: the register it writes, the expected value,
// the expected next PC and the expected number of cycles.
// Compile with +define+PIPELINE to run the same programs on the pipelined CPU. PC and cycle
// checks apply to the multi-cycle CPU only, because the pipeline overlaps instructions.
`timescale 1ns/1ps
`ifndef DIR
`define DIR "core_test/programs/"
`endif

module tb_core;
    reg         clk, reset;
    wire [15:0] PCOut;
    wire        InstrDone;
    integer     errors, checks, cycles, i, n;
    reg [15:0]  before1, before2;
    reg [8*16-1:0] program_name;

`ifdef PIPELINE
    pipe_cpu dut (.clk(clk), .reset(reset), .PCOut(PCOut), .InstrDone(InstrDone));
    localparam MULTI = 0;
`else
    cpu      dut (.clk(clk), .reset(reset), .PCOut(PCOut), .InstrDone(InstrDone));
    localparam MULTI = 1;
`endif

    initial clk = 0;
    always #5 clk = ~clk;

    // ------------------------------ helper tasks ------------------------------
    task check(input [8*24-1:0] what, input [15:0] actual, input [15:0] expected);
        begin
            checks = checks + 1;
            if (actual !== expected) begin
                errors = errors + 1;
                $display("  FAIL %0s: %0s = %h, expected %h", program_name, what, actual, expected);
            end
        end
    endtask

    // Clears both memories and holds reset. The caller then loads the program.
    task prepare(input [8*16-1:0] name);
        begin
            program_name = name;
            reset = 1;
            repeat (2) @(posedge clk);
            #1;
            for (i = 0; i < 256; i = i + 1) begin
                dut.u_imem.mem[i] = 16'd0;
                dut.u_dmem.mem[i] = 16'd0;
            end
        end
    endtask

    task start;
        begin
            $display("--- %0s", program_name);
            @(posedge clk); #1;
            reset = 0;
        end
    endtask

    // Runs one instruction to completion and checks its effects.
    task step(input [8*24-1:0] text, input [2:0] rd, input [15:0] value,
              input [15:0] next_pc, input integer expected_cycles);
        reg finished;
        begin
            cycles = 0; finished = 0;
            while (!finished) begin
                #8;                                  // just before the rising edge
                finished = InstrDone;
                @(posedge clk); #1;
                cycles = cycles + 1;
                if (cycles > 20) begin
                    $display("  FAIL %0s: %0s never completed", program_name, text);
                    $finish;
                end
            end
            check(text, dut.u_datapath.u_reg_file.regs[rd], value);
            check("R0", dut.u_datapath.u_reg_file.regs[0], 16'd0);
            if (MULTI) begin
                check({text, " next PC"}, PCOut, next_pc);
                check({text, " cycles"}, cycles[15:0], expected_cycles[15:0]);
                $display("  %-20s R%0d=%h  PC=%h  cycles=%0d", text, rd,
                         dut.u_datapath.u_reg_file.regs[rd], PCOut, cycles);
            end else
                $display("  %-20s R%0d=%h", text, rd, dut.u_datapath.u_reg_file.regs[rd]);
        end
    endtask

    task check_mem(input [15:0] address, input [15:0] expected);
        begin
            check("data memory word", dut.u_dmem.mem[address], expected);
            $display("  mem[%h] = %h", address, dut.u_dmem.mem[address]);
        end
    endtask

    // ---------------------------------- tests ----------------------------------
    initial begin
        errors = 0; checks = 0; reset = 1;
        if ($test$plusargs("vcd")) begin $dumpfile("build/tb_core.vcd"); $dumpvars(0, tb_core); end

        // R-type instructions ----------------------------------------------------
        prepare("r_type");
        $readmemb({`DIR, "r_type.bin"}, dut.u_imem.mem, 0, 27);
        start;
        step("ADDI R1,R0,12",   1, 16'h000C,  1, 4);
        step("ADDI R2,R0,10",   2, 16'h000A,  2, 4);
        step("ADD  R3,R1,R2",   3, 16'h0016,  3, 4);
        step("SUB  R3,R1,R2",   3, 16'h0002,  4, 4);
        step("SUB  R3,R2,R1",   3, 16'hFFFE,  5, 4);
        step("AND  R3,R1,R2",   3, 16'h0008,  6, 4);
        step("OR   R3,R1,R2",   3, 16'h000E,  7, 4);
        step("XOR  R3,R1,R2",   3, 16'h0006,  8, 4);
        step("NOR  R3,R1,R2",   3, 16'hFFF1,  9, 4);
        step("ADDI R4,R0,-1",   4, 16'hFFFF, 10, 4);
        step("ADDI R5,R0,15",   5, 16'h000F, 11, 4);
        step("SLL  by 15",      3, 16'h8000, 12, 4);
        step("ADD  8000+8000",  3, 16'h0000, 13, 4);
        step("SRL  by 15",      3, 16'h0001, 14, 4);
        step("ADDI R5,R5,1",    5, 16'h0010, 15, 4);
        step("SLL  by 16 -> 0", 3, 16'hFFFF, 16, 4);
        step("ADDI R5,R5,3",    5, 16'h0013, 17, 4);
        step("SLL  by 19 -> 3", 3, 16'hFFF8, 18, 4);
        step("SRL  by 19 -> 3", 3, 16'h1FFF, 19, 4);
        step("CLR  R3",         3, 16'h0000, 20, 4);
        step("MOVZ true",       3, 16'h000C, 21, 4);
        step("MOVZ false",      3, 16'h000C, 22, 4);
        step("MOVZ false Rd=Rt",5, 16'h0013, 23, 4);
        step("MOVZ to R0",      0, 16'h0000, 24, 4);
        step("ADD  to R0",      0, 16'h0000, 25, 4);
        step("ADDI to R0",      0, 16'h0000, 26, 4);
        step("ADD  R6,R0,R0",   6, 16'h0000, 27, 4);
        step("J    0",          0, 16'h0000, 27, 2);

        // Immediates -------------------------------------------------------------
        prepare("immediate");
        $readmemb({`DIR, "immediate.bin"}, dut.u_imem.mem, 0, 9);
        start;
        step("ADDI R1,R0,15",   1, 16'h000F,  1, 4);
        step("ADDI R1,R0,-16",  1, 16'hFFF0,  2, 4);
        step("ADDI R1,R1,15",   1, 16'hFFFF,  3, 4);
        step("ANDI R2,R1,31",   2, 16'h001F,  4, 4);
        step("ANDI R2,R1,16",   2, 16'h0010,  5, 4);
        step("ORI  R3,R0,31",   3, 16'h001F,  6, 4);
        step("ORI  R3,R0,16",   3, 16'h0010,  7, 4);
        step("ORI  R3,R3,5",    3, 16'h0015,  8, 4);
        step("ADDI R1,R1,1",    1, 16'h0000,  9, 4);

        // Memory -----------------------------------------------------------------
        prepare("memory");
        $readmemb({`DIR, "memory.bin"}, dut.u_imem.mem, 0, 19);
        dut.u_dmem.mem[0]  = 16'h1111;   dut.u_dmem.mem[4]  = 16'h1280;
        dut.u_dmem.mem[16] = 16'hFF7F;   dut.u_dmem.mem[31] = 16'h2222;
        dut.u_dmem.mem[16'hFFFF] = 16'h3333;
        start;
        step("ADDI R1,R0,15",   1, 16'h000F,  1, 4);
        step("ADDI R1,R1,1",    1, 16'h0010,  2, 4);
        step("LW   R2,0(R1)",   2, 16'hFF7F,  3, 5);
        step("LW   R3,15(R1)",  3, 16'h2222,  4, 5);
        step("LW   R4,-16(R1)", 4, 16'h1111,  5, 5);
        step("LW   R4,-1(R0)",  4, 16'h3333,  6, 5);
        step("LB   positive",   5, 16'h007F,  7, 5);
        step("LB   negative",   5, 16'hFF80,  8, 5);
        step("SW   R3,1(R1)",   3, 16'h2222,  9, 4);   check_mem(17, 16'h2222);
        step("SW   R4,-2(R1)",  4, 16'h3333, 10, 4);   check_mem(14, 16'h3333);
        step("LW   R6,1(R1)",   6, 16'h2222, 11, 5);
        step("SWAP R6,0(R1)",   6, 16'hFF7F, 12, 5);   check_mem(16, 16'h2222);
        step("LW   R2,0(R1)",   2, 16'h2222, 13, 5);
        step("SWAP R1,1(R1)",   1, 16'h2222, 14, 5);   check_mem(17, 16'h0010);
        step("LW   R3,2(R0)",   3, 16'h0000, 15, 5);
        step("ADDI R3,R0,14",   3, 16'h000E, 16, 4);
        step("SWAP R0,0(R3)",   0, 16'h0000, 17, 5);   check_mem(14, 16'h0000);
        step("LW   R0,4(R0)",   0, 16'h0000, 18, 5);
        step("LW   R3,3(R3)",   3, 16'h0010, 19, 5);
        check_mem(4, 16'h1280);                        // loads do not change memory

        // Branches and jumps -----------------------------------------------------
        prepare("control_flow");
        $readmemb({`DIR, "control_flow.bin"}, dut.u_imem.mem, 0, 16);
        start;
        step("ADDI R1,R0,3",    1, 16'd3,  1, 4);
        step("ADDI R2,R0,3",    2, 16'd3,  2, 4);
        step("BEQ  taken",      6, 16'd0,  4, 3);
        step("BNE  not taken",  6, 16'd0,  5, 3);
        step("BEQ  not taken",  6, 16'd0,  6, 3);
        step("ADDI R3,R3,2",    3, 16'd2,  7, 4);
        step("ADDI R1,R1,-1",   1, 16'd2,  8, 4);
        step("BNE  taken back", 6, 16'd0,  6, 3);
        step("ADDI R3,R3,2",    3, 16'd4,  7, 4);
        step("ADDI R1,R1,-1",   1, 16'd1,  8, 4);
        step("BNE  taken back", 6, 16'd0,  6, 3);
        step("ADDI R3,R3,2",    3, 16'd6,  7, 4);
        step("ADDI R1,R1,-1",   1, 16'd0,  8, 4);
        step("BNE  not taken",  6, 16'd0,  9, 3);
        step("J    forward",    6, 16'd0, 13, 2);
        step("JAL  backward",   7, 16'd14, 11, 2);
        step("ADDI R4,R4,5",    4, 16'd5, 12, 4);
        step("JR   R7",         7, 16'd14, 14, 3);
        step("JAL  backward",   7, 16'd15, 11, 2);
        step("ADDI R4,R4,5",    4, 16'd10, 12, 4);
        step("JR   R7",         7, 16'd15, 15, 3);
        step("ADDI R5,R0,1",    5, 16'd1, 16, 4);
        step("J    0",          6, 16'd0, 16, 2);
        step("J    0",          6, 16'd0, 16, 2);

        // Encoding examples of Section 4.4 ---------------------------------------
        prepare("encoding");
        $readmemb({`DIR, "encoding.bin"}, dut.u_imem.mem, 0, 20);
        dut.u_dmem.mem[10] = 16'h5A5A;
        start;
        step("ADDI R1,R0,5",    1, 16'h0005,  1, 4);
        step("ADDI R2,R0,7",    2, 16'h0007,  2, 4);
        step("ADDI R4,R0,2",    4, 16'h0002,  3, 4);
        step("ADDI R4,R4,-1",   4, 16'h0001,  4, 4);
        step("6B28 ADD",        3, 16'h000C,  5, 4);
        step("5E43 LW",         6, 16'h5A5A,  6, 5);
        step("FC1D BNE taken",  4, 16'h0001,  3, 3);
        step("ADDI R4,R4,-1",   4, 16'h0000,  4, 4);
        step("6B28 ADD",        3, 16'h000C,  5, 4);
        step("5E43 LW",         6, 16'h5A5A,  6, 5);
        step("FC1D BNE not",    4, 16'h0000,  7, 3);
        step("8D1C ADDI",       5, 16'hFFFC,  8, 4);
        step("080C JAL",        7, 16'h0009, 20, 2);
        step("J    0",          1, 16'h0005, 20, 2);

        // Unused opcodes ---------------------------------------------------------
        prepare("unused_opcodes");
        $readmemb({`DIR, "unused_opcodes.bin"}, dut.u_imem.mem, 0, 12);
        start;
        step("ADDI R1,R0,9",    1, 16'h0009, 1, 4);
        for (i = 2; i <= 11; i = i + 1)
            step("unused opcode", 1, 16'h0009, i[15:0], 2);
        step("ADDI R2,R1,1",    2, 16'h000A, 12, 4);
        for (i = 3; i < 8; i = i + 1)
            check("untouched register", dut.u_datapath.u_reg_file.regs[i], 16'd0);
        for (i = 0; i < 256; i = i + 1)
            check("untouched memory", dut.u_dmem.mem[i], 16'd0);

        // Hazard programs. On the multi-cycle CPU there are no hazards, so the same results are
        // expected; tb_hazard.v checks the stalls and flushes of the pipeline. ------------------
        prepare("hazard_forward");
        $readmemb({`DIR, "hazard_forward.bin"}, dut.u_imem.mem, 0, 14);
        start;
        step("ADDI R1,R0,5",    1, 16'h0005,  1, 4);
        step("ADD  R2,R1,R1",   2, 16'h000A,  2, 4);
        step("ADD  R3,R1,R2",   3, 16'h000F,  3, 4);
        step("ADD  R4,R1,R2",   4, 16'h000F,  4, 4);
        step("ADD  R5,R1,R3",   5, 16'h0014,  5, 4);
        step("ADDI R1,R0,1",    1, 16'h0001,  6, 4);
        step("ADDI R1,R1,2",    1, 16'h0003,  7, 4);
        step("ADDI R1,R1,3",    1, 16'h0006,  8, 4);
        step("SUB  R6,R1,R5",   6, 16'hFFF2,  9, 4);
        step("ADDI R0,R0,7",    0, 16'h0000, 10, 4);
        step("ADD  R5,R0,R0",   5, 16'h0000, 11, 4);
        step("ADDI R2,R0,12",   2, 16'h000C, 12, 4);
        step("SW   R2,3(R0)",   2, 16'h000C, 13, 4);   check_mem(3,  16'h000C);
        step("SW   R2,1(R2)",   2, 16'h000C, 14, 4);   check_mem(13, 16'h000C);

        prepare("hazard_load_use");
        $readmemb({`DIR, "hazard_load_use.bin"}, dut.u_imem.mem, 0, 18);
        dut.u_dmem.mem[3] = 16'h0012;   dut.u_dmem.mem[4] = 16'h0080;   dut.u_dmem.mem[6] = 16'h0002;
        start;
        step("LW   R1,3(R0)",   1, 16'h0012,  1, 5);
        step("ADD  R2,R1,R1",   2, 16'h0024,  2, 4);
        step("LW   R3,3(R0)",   3, 16'h0012,  3, 5);
        step("ADDI R4,R0,1",    4, 16'h0001,  4, 4);
        step("ADD  R5,R3,R4",   5, 16'h0013,  5, 4);
        step("LB   R6,4(R0)",   6, 16'hFF80,  6, 5);
        step("SW   R6,5(R0)",   6, 16'hFF80,  7, 4);   check_mem(5, 16'hFF80);
        step("SWAP R2,3(R0)",   2, 16'h0012,  8, 5);   check_mem(3, 16'h0024);
        step("ADD  R7,R0,R2",   7, 16'h0012,  9, 4);
        step("LW   R1,6(R0)",   1, 16'h0002, 10, 5);
        step("LW   R1,1(R1)",   1, 16'h0024, 11, 5);
        step("BEQ  not taken",  1, 16'h0024, 12, 3);
        step("LW   R2,3(R0)",   2, 16'h0024, 13, 5);
        step("ADDI R4,R0,8",    4, 16'h0008, 14, 4);
        step("LW   R0,3(R0)",   0, 16'h0000, 15, 5);
        step("ADD  R3,R0,R0",   3, 16'h0000, 16, 4);

        prepare("hazard_branch");
        $readmemb({`DIR, "hazard_branch.bin"}, dut.u_imem.mem, 0, 20);
        dut.u_dmem.mem[10] = 16'd18;
        start;
        step("ADDI R1,R0,1",    1, 16'h0001,  1, 4);
        step("ADDI R2,R0,1",    2, 16'h0001,  2, 4);
        step("BEQ  taken",      6, 16'h0000,  5, 3);
        step("ADDI R1,R1,1",    1, 16'h0002,  6, 4);
        step("BNE  taken",      6, 16'h0000,  9, 3);
        step("BEQ  not taken",  7, 16'h0000, 10, 3);
        step("ADDI R3,R0,3",    3, 16'h0003, 11, 4);
        step("ADDI R4,R0,15",   4, 16'h000F, 12, 4);
        step("JR   R4",         1, 16'h0002, 15, 3);
        step("LW   R5,10(R0)",  5, 16'h0012, 16, 5);
        step("JR   R5",         6, 16'h0000, 18, 3);
        step("J    0",          6, 16'h0000, 18, 2);   check_mem(9, 16'h0000);

        prepare("hazard_jump");
        $readmemb({`DIR, "hazard_jump.bin"}, dut.u_imem.mem, 0, 8);
        start;
        step("J    a",          6, 16'h0000,  2, 2);
        step("JAL  sub",        7, 16'h0003,  5, 2);
        step("JR   R7",         7, 16'h0003,  3, 3);
        step("ADDI R1,R1,1",    1, 16'h0001,  4, 4);
        step("J    end",        6, 16'h0000,  7, 2);
        step("ADD  R2,R7,R7",   2, 16'h0006,  8, 4);
        step("J    0",          6, 16'h0000,  8, 2);

        prepare("hazard_movz");
        $readmemb({`DIR, "hazard_movz.bin"}, dut.u_imem.mem, 0, 10);
        start;
        step("ADDI R1,R0,7",    1, 16'h0007,  1, 4);
        step("ADDI R2,R0,9",    2, 16'h0009,  2, 4);
        step("MOVZ true",       2, 16'h0007,  3, 4);
        step("ADD  R3,R2,R0",   3, 16'h0007,  4, 4);
        step("ADDI R2,R0,9",    2, 16'h0009,  5, 4);
        step("MOVZ false",      2, 16'h0009,  6, 4);
        step("ADD  R4,R2,R0",   4, 16'h0009,  7, 4);
        step("ADD  R5,R2,R0",   5, 16'h0009,  8, 4);
        step("ADDI R6,R0,0",    6, 16'h0000,  9, 4);
        step("MOVZ true",       5, 16'h0007, 10, 4);

        prepare("hazard_swap");
        $readmemb({`DIR, "hazard_swap.bin"}, dut.u_imem.mem, 0, 9);
        dut.u_dmem.mem[3] = 16'hAAAA;   dut.u_dmem.mem[4] = 16'hBBBB;   dut.u_dmem.mem[12] = 16'hCCCC;
        start;
        step("ADDI R1,R0,1",    1, 16'h0001,  1, 4);
        step("SWAP R1,3(R0)",   1, 16'hAAAA,  2, 5);   check_mem(3, 16'h0001);
        step("SWAP R1,4(R0)",   1, 16'hBBBB,  3, 5);   check_mem(4, 16'hAAAA);
        step("LW   R2,4(R0)",   2, 16'hAAAA,  4, 5);
        step("SW   R1,5(R0)",   1, 16'hBBBB,  5, 4);   check_mem(5, 16'hBBBB);
        step("LW   R3,5(R0)",   3, 16'hBBBB,  6, 5);
        step("ADDI R4,R0,10",   4, 16'h000A,  7, 4);
        step("SWAP R4,2(R4)",   4, 16'hCCCC,  8, 5);   check_mem(12, 16'h000A);
        step("ADD  R5,R4,R0",   5, 16'hCCCC,  9, 4);

        // Largest and smallest offsets, placed at the addresses they reach ------------------------
        prepare("offset_limits");
        dut.u_imem.mem[0]        = 16'hCBFF;           //    0: J    +1023     -> 1023
        dut.u_imem.mem[1023]     = 16'h600F;           // 1023: BEQ  R0,R0,+15 -> 1038
        dut.u_imem.mem[1038]     = 16'h8901;           // 1038: ADDI R1,R0,1
        dut.u_imem.mem[1039]     = 16'h0C00;           // 1039: JAL  -1024     -> 15, R7 = 1040
        dut.u_imem.mem[15]       = 16'hF910;           //   15: BNE  R1,R0,-16 -> FFFF (16-bit PC)
        dut.u_imem.mem[16'hFFFF] = 16'h8A02;           // FFFF: ADDI R2,R0,2
        start;
        step("J    +1023",      0, 16'h0000, 1023, 2);
        step("BEQ  +15",        0, 16'h0000, 1038, 3);
        step("ADDI R1,R0,1",    1, 16'h0001, 1039, 4);
        step("JAL  -1024",      7, 16'd1040,   15, 2);
        step("BNE  -16",        1, 16'h0001, 16'hFFFF, 3);
        step("ADDI R2,R0,2",    2, 16'h0002,    0, 4);

        // Reset in every cycle of a program with stores: the reset edge clears the registers and
        // writes nothing to memory, and the program then runs correctly from address 0 -----------
        prepare("reset");
        dut.u_imem.mem[0] = 16'h8E08;                  // 0: ADDI R6,R0,8
        dut.u_imem.mem[1] = 16'h8D03;                  // 1: ADDI R5,R0,3
        dut.u_imem.mem[2] = 16'h1E1F;                  // 2: SW   R6,-1(R0)   mem[FFFF] = 8
        dut.u_imem.mem[3] = 16'hDD1F;                  // 3: SWAP R5,-1(R0)   R5 = 8, mem[FFFF] = 3
        dut.u_imem.mem[4] = 16'h1D02;                  // 4: SW   R5,2(R0)    mem[2] = 8
        dut.u_imem.mem[5] = 16'hC800;                  // 5: J    0
        $display("--- reset");
        for (n = 0; n < 26; n = n + 1) begin
            dut.u_dmem.mem[16'hFFFF] = 16'hAAAA;   dut.u_dmem.mem[2] = 16'hBBBB;
            reset = 0;
            repeat (n) @(posedge clk);
            #1 reset = 1;
            before1 = dut.u_dmem.mem[16'hFFFF];    before2 = dut.u_dmem.mem[2];
            @(posedge clk); #1;
            check("mem[FFFF] at reset", dut.u_dmem.mem[16'hFFFF], before1);
            check("mem[2] at reset", dut.u_dmem.mem[2], before2);
            check("PC after reset", PCOut, 16'd0);
            check("R5 after reset", dut.u_datapath.u_reg_file.regs[5], 16'd0);
            check("R6 after reset", dut.u_datapath.u_reg_file.regs[6], 16'd0);
            reset = 0;
            repeat (40) @(posedge clk);
            #1;
            check("mem[FFFF] after restart", dut.u_dmem.mem[16'hFFFF], 16'h0003);
            check("mem[2] after restart", dut.u_dmem.mem[2], 16'h0008);
            check("R5 after restart", dut.u_datapath.u_reg_file.regs[5], 16'h0008);
            reset = 1;
            @(posedge clk); #1;
        end
        $display("  reset applied after 0 to 25 cycles");

        if (errors == 0) $display("RESULT: PASS  (%0d checks)", checks);
        else             $display("RESULT: FAIL  (%0d of %0d checks failed)", errors, checks);
        $finish;
    end
endmodule
