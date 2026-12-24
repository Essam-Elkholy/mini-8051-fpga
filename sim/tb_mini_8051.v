`timescale 1ns/1ps

module tb_mini_8051;

    reg        clk;
    reg        rst;
    reg        step_en;
    reg  [7:0] start_pc;

    wire [7:0] rom_addr, rom_data;
    wire [7:0] pc, acc, r0, r1, last_ram_addr, last_ram_data, ir, operand;
    wire       unk_op;
    wire       flag_cy, flag_ac, flag_ov, flag_p, flag_z;
    wire       phase_fetch, phase_decode, phase_exec;

    integer errors;

    initial clk = 1'b0;
    always #10 clk = ~clk;

    prog_rom u_rom (
        .address (rom_addr),
        .clock   (clk),
        .q       (rom_data)
    );

    mini_8051_core u_dut (
        .clk           (clk),
        .rst           (rst),
        .step_en       (step_en),
        .start_pc      (start_pc),
        .rom_addr      (rom_addr),
        .rom_data      (rom_data),
        .pc            (pc),
        .acc           (acc),
        .r0            (r0),
        .r1            (r1),
        .last_ram_addr (last_ram_addr),
        .last_ram_data (last_ram_data),
        .ir            (ir),
        .operand       (operand),
        .unk_op        (unk_op),
        .flag_cy       (flag_cy),
        .flag_ac       (flag_ac),
        .flag_ov       (flag_ov),
        .flag_p        (flag_p),
        .flag_z        (flag_z),
        .phase_fetch   (phase_fetch),
        .phase_decode  (phase_decode),
        .phase_exec    (phase_exec)
    );

    task pulse_step;
        begin
            @(negedge clk); step_en = 1'b1;
            @(negedge clk); step_en = 1'b0;
            repeat (5) @(posedge clk);
        end
    endtask

    task exec_one_inst;
        begin
            if (!phase_fetch) begin
                $display("FAIL @%0t: Expected FETCH before instruction", $time);
                errors = errors + 1;
            end
            pulse_step();
            if (!phase_decode) begin
                $display("FAIL @%0t: Expected DECODE", $time);
                errors = errors + 1;
            end
            pulse_step();
            if (!phase_exec) begin
                $display("FAIL @%0t: Expected EXEC", $time);
                errors = errors + 1;
            end
            pulse_step();
        end
    endtask

    task check_state;
        input [8*24-1:0] label;
        input [7:0]      exp_pc, exp_acc, exp_r0, exp_r1;
        input [4:0]      exp_flags;
        begin
            if (pc !== exp_pc || acc !== exp_acc || r0 !== exp_r0 || r1 !== exp_r1 ||
                {flag_z, flag_p, flag_ov, flag_ac, flag_cy} !== exp_flags) begin
                $display("FAIL [%0s]: Got PC=%02H A=%02H R0=%02H R1=%02H ZPOAC=%05b | Exp PC=%02H A=%02H R0=%02H R1=%02H ZPOAC=%05b",
                    label, pc, acc, r0, r1, {flag_z, flag_p, flag_ov, flag_ac, flag_cy},
                    exp_pc, exp_acc, exp_r0, exp_r1, exp_flags);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: PC=%02H A=%02H R0=%02H R1=%02H ZPOAC=%05b",
                    label, pc, acc, r0, r1, {flag_z, flag_p, flag_ov, flag_ac, flag_cy});
            end
        end
    endtask

    initial begin
        errors   = 0;
        rst      = 1'b1;
        step_en  = 1'b0;
        start_pc = 8'h00;

        repeat (4) @(posedge clk);
        rst = 1'b0;
        repeat (5) @(posedge clk);

        exec_one_inst(); check_state("NOP",          8'h01, 8'h00, 8'h00, 8'h00, 5'b10000);
        exec_one_inst(); check_state("MOV A,#05",    8'h03, 8'h05, 8'h00, 8'h00, 5'b00000);
        exec_one_inst(); check_state("MOV R0,#03",   8'h05, 8'h05, 8'h03, 8'h00, 5'b00000);
        exec_one_inst(); check_state("MOV R1,#04",   8'h07, 8'h05, 8'h03, 8'h04, 5'b00000);
        exec_one_inst(); check_state("CLR C",        8'h08, 8'h05, 8'h03, 8'h04, 5'b00000);

        exec_one_inst(); check_state("ADD #05 (1)",  8'h0A, 8'h0A, 8'h03, 8'h04, 5'b00000);
        exec_one_inst(); check_state("DJNZ (1)",     8'h08, 8'h0A, 8'h02, 8'h04, 5'b00000);
        exec_one_inst(); check_state("ADD #05 (2)",  8'h0A, 8'h0F, 8'h02, 8'h04, 5'b00000);
        exec_one_inst(); check_state("DJNZ (2)",     8'h08, 8'h0F, 8'h01, 8'h04, 5'b00000);
        exec_one_inst(); check_state("ADD #05 (3)",  8'h0A, 8'h14, 8'h01, 8'h04, 5'b00010);
        exec_one_inst(); check_state("DJNZ (exit)",  8'h0C, 8'h14, 8'h00, 8'h04, 5'b00010);

        exec_one_inst(); check_state("MOV 30H,A",    8'h0E, 8'h14, 8'h00, 8'h04, 5'b00010);
        if (last_ram_addr !== 8'h30 || last_ram_data !== 8'h14) begin
            $display("FAIL [RAM30]: addr=%02H data=%02H", last_ram_addr, last_ram_data);
            errors = errors + 1;
        end
        exec_one_inst(); check_state("MOV R0,#05",   8'h10, 8'h14, 8'h05, 8'h04, 5'b00010);
        exec_one_inst(); check_state("ADD A,R0",     8'h11, 8'h19, 8'h05, 8'h04, 5'b01000);
        exec_one_inst(); check_state("SUBB A,R1",    8'h12, 8'h15, 8'h05, 8'h04, 5'b01000);
        exec_one_inst(); check_state("INC A",        8'h13, 8'h16, 8'h05, 8'h04, 5'b01000);
        exec_one_inst(); check_state("ANL A,#0F",    8'h15, 8'h06, 8'h05, 8'h04, 5'b00000);
        exec_one_inst(); check_state("RL A",         8'h16, 8'h0C, 8'h05, 8'h04, 5'b00000);
        exec_one_inst(); check_state("MOV 31H,A",    8'h18, 8'h0C, 8'h05, 8'h04, 5'b00000);
        exec_one_inst(); check_state("MOV A,30H",    8'h1A, 8'h14, 8'h05, 8'h04, 5'b00000);
        exec_one_inst(); check_state("ANL A,#00",    8'h1C, 8'h00, 8'h05, 8'h04, 5'b10000);
        exec_one_inst(); check_state("JZ DONE",      8'h20, 8'h00, 8'h05, 8'h04, 5'b10000);
        exec_one_inst(); check_state("MOV A,31H",    8'h22, 8'h0C, 8'h05, 8'h04, 5'b00000);
        exec_one_inst(); check_state("SJMP START",   8'h00, 8'h0C, 8'h05, 8'h04, 5'b00000);

        // flags and unknown opcode test
        u_rom.mem[8'h40] = 8'h74; u_rom.mem[8'h41] = 8'h7F;
        u_rom.mem[8'h42] = 8'h24; u_rom.mem[8'h43] = 8'h01;
        u_rom.mem[8'h44] = 8'h60; u_rom.mem[8'h45] = 8'h05;
        u_rom.mem[8'h46] = 8'h79; u_rom.mem[8'h47] = 8'h01;
        u_rom.mem[8'h48] = 8'h99;
        u_rom.mem[8'h49] = 8'h74; u_rom.mem[8'h4A] = 8'h00;
        u_rom.mem[8'h4B] = 8'h99;
        u_rom.mem[8'h4C] = 8'hA5;

        rst = 1'b1; start_pc = 8'h40;
        repeat (4) @(posedge clk);
        rst = 1'b0;
        repeat (5) @(posedge clk);

        exec_one_inst(); check_state("MOV A,#7F",     8'h42, 8'h7F, 8'h00, 8'h00, 5'b01000);
        exec_one_inst(); check_state("ADD OV+AC",     8'h44, 8'h80, 8'h00, 8'h00, 5'b01110);
        exec_one_inst(); check_state("JZ not-taken",  8'h46, 8'h80, 8'h00, 8'h00, 5'b01110);
        exec_one_inst(); check_state("MOV R1,#01",    8'h48, 8'h80, 8'h00, 8'h01, 5'b01110);
        exec_one_inst(); check_state("SUBB OV+AC",    8'h49, 8'h7F, 8'h00, 8'h01, 5'b01110);
        exec_one_inst(); check_state("MOV A,#00",     8'h4B, 8'h00, 8'h00, 8'h01, 5'b10110);
        exec_one_inst(); check_state("SUBB Borrow",   8'h4C, 8'hFF, 8'h00, 8'h01, 5'b00011);

        if (!unk_op || ir !== 8'hA5) begin
            $display("FAIL [UNK OP]: unk_op=%b ir=%02H", unk_op, ir);
            errors = errors + 1;
        end else begin
            $display("PASS [UNK OP detect]: unk_op=1 ir=A5");
        end
        exec_one_inst(); check_state("UNK OP as NOP", 8'h4D, 8'hFF, 8'h00, 8'h01, 5'b00011);

        if (errors == 0)
            $display("\n=== ALL MINI-8051 TESTS PASSED ===");
        else
            $display("\n=== TESTS FAILED (%0d errors) ===", errors);

        $stop;
    end

endmodule
