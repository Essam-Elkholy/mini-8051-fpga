module top_mini_8051 #(
    parameter integer CLK_FREQ_HZ        = 50_000_000,
    parameter         LED_ACTIVE_LOW     = 1'b1,
    parameter         SEG_ACTIVE_LOW     = 1'b1,
    parameter         DIG_ACTIVE_LOW     = 1'b1,
    parameter         PB_ACTIVE_LOW      = 1'b1,
    parameter         ENABLE_PROG_OFFSET = 1'b0
) (
    input  wire       clk_50m,
    input  wire       cpu_reset_n,
    input  wire [3:0] pb,
    input  wire [3:0] sw,
    output wire [7:0] led,
    output wire [7:0] seg,
    output wire [3:0] dig,
    output wire       seg_extra,
    output wire [7:0] lcd_data,
    output wire       lcd_rs,
    output wire       lcd_rw,
    output wire       lcd_e,
    output wire       lcd_guard
);

    reg rst_sync1 = 1'b1, rst_sync2 = 1'b1;
    always @(posedge clk_50m or negedge cpu_reset_n) begin
        if (!cpu_reset_n) begin
            rst_sync1 <= 1'b1;
            rst_sync2 <= 1'b1;
        end else begin
            rst_sync1 <= 1'b0;
            rst_sync2 <= rst_sync1;
        end
    end
    wire sys_rst = rst_sync2;

    assign lcd_guard = 1'b1;
    assign seg_extra = SEG_ACTIVE_LOW;

    wire       step_en;
    wire       page_next;
    wire [3:0] sw_sync;

    clk_and_buttons #(
        .CLK_FREQ_HZ   (CLK_FREQ_HZ),
        .PB_ACTIVE_LOW (PB_ACTIVE_LOW)
    ) u_clk_btn (
        .clk       (clk_50m),
        .rst       (sys_rst),
        .pb        (pb),
        .sw        (sw),
        .step_en   (step_en),
        .page_next (page_next),
        .sw_sync   (sw_sync)
    );

    wire [7:0] start_pc = ENABLE_PROG_OFFSET ? {~sw_sync[3:2], 6'h00} : 8'h00;

    wire [7:0] rom_addr;
    wire [7:0] rom_data;

    prog_rom u_prog_rom (
        .address (rom_addr),
        .clock   (clk_50m),
        .q       (rom_data)
    );

    wire [7:0] pc;
    wire [7:0] acc;
    wire [7:0] r0;
    wire [7:0] r1;
    wire [7:0] last_ram_addr;
    wire [7:0] last_ram_data;
    wire [7:0] ir;
    wire [7:0] operand;
    wire       unk_op;
    wire       flag_cy, flag_ac, flag_ov, flag_p, flag_z;
    wire       phase_fetch, phase_decode, phase_exec;

    mini_8051_core u_core (
        .clk           (clk_50m),
        .rst           (sys_rst),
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

    // LEDs: CY AC OV P Z FETCH DECODE EXEC
    wire [7:0] led_int = {
        phase_exec,
        phase_decode,
        phase_fetch,
        flag_z,
        flag_p,
        flag_ov,
        flag_ac,
        flag_cy
    };
    assign led = LED_ACTIVE_LOW ? ~led_int : led_int;

    seg7_display #(
        .CLK_FREQ_HZ    (CLK_FREQ_HZ),
        .SEG_ACTIVE_LOW (SEG_ACTIVE_LOW),
        .DIG_ACTIVE_LOW (DIG_ACTIVE_LOW)
    ) u_seg7 (
        .clk           (clk_50m),
        .rst           (sys_rst),
        .page_next     (page_next),
        .pc            (pc),
        .acc           (acc),
        .r0            (r0),
        .r1            (r1),
        .last_ram_addr (last_ram_addr),
        .last_ram_data (last_ram_data),
        .seg           (seg),
        .dig           (dig)
    );

    lcd_controller #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ)
    ) u_lcd (
        .clk      (clk_50m),
        .rst      (sys_rst),
        .ir       (ir),
        .operand  (operand),
        .unk_op   (unk_op),
        .acc      (acc),
        .r0       (r0),
        .pc       (pc),
        .lcd_data (lcd_data),
        .lcd_rs   (lcd_rs),
        .lcd_rw   (lcd_rw),
        .lcd_e    (lcd_e)
    );

endmodule
