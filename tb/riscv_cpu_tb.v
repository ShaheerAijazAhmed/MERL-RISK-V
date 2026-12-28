// Runs the four test programs stored in the ROMs of MERL.circ
`timescale 1ns / 1ns

module riscv_cpu_tb;
    reg clk = 0;
    reg reset = 1;
    wire [31:0] pc;
    integer i, errors = 0;

    riscv_cpu dut (.clk(clk), .reset(reset), .pc(pc));

    always #5 clk = ~clk;

    task clear;
        begin
            reset = 1;
            for (i = 0; i < 128; i = i + 1) dut.imem[i] = 32'b0;
            for (i = 0; i < 256; i = i + 1) dut.dmem[i] = 32'b0;
            for (i = 0; i < 32;  i = i + 1) dut.rf.regs[i] = 32'b0;
        end
    endtask

    task run;
        begin
            repeat (2) @(negedge clk);
            reset = 0;
            repeat (10) @(negedge clk);
        end
    endtask

    task check(input [31:0] got, input [31:0] want, input [127:0] name);
        if (got !== want) begin
            errors = errors + 1;
            $display("FAIL %0s: got %0d, want %0d", name, got, want);
        end
    endtask

    initial begin
        // add, sw, beq
        clear;
        dut.imem[0] = 32'h00500093; dut.imem[1] = 32'h00500113;
        dut.imem[2] = 32'h002081b3; dut.imem[3] = 32'h00302023;
        dut.imem[4] = 32'h00208263;
        run;
        check(dut.rf.regs[3], 10, "add x3");
        check(dut.dmem[0], 10, "sw mem0");

        // sw then lw
        clear;
        dut.imem[0] = 32'h00400093; dut.imem[1] = 32'h02200113;
        dut.imem[2] = 32'h0020a023; dut.imem[3] = 32'h0000a183;
        run;
        check(dut.dmem[1], 34, "sw mem1");
        check(dut.rf.regs[3], 34, "lw x3");

        // jal
        clear;
        dut.imem[0] = 32'h008000ef; dut.imem[1] = 32'h00000013;
        dut.imem[2] = 32'h02a00193;
        run;
        check(dut.rf.regs[1], 4, "jal x1");
        check(dut.rf.regs[3], 42, "jal target");

        // beq taken
        clear;
        dut.imem[0] = 32'h00500093; dut.imem[1] = 32'h00500113;
        dut.imem[2] = 32'h00208663; dut.imem[3] = 32'h06300193;
        dut.imem[4] = 32'h02a00213;
        run;
        check(dut.rf.regs[3], 0, "beq skip x3");
        check(dut.rf.regs[4], 0, "beq skip x4");

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TESTS FAILED", errors);
        $finish;
    end
endmodule
