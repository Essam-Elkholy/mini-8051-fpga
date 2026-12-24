module board_sanity_test #(
    parameter integer CLK_FREQ_HZ    = 50_000_000,
    parameter         LED_ACTIVE_LOW = 1'b1,
    parameter         SEG_ACTIVE_LOW = 1'b1,
    parameter         DIG_ACTIVE_LOW = 1'b1,
    parameter         PB_ACTIVE_LOW  = 1'b1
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

    reg rst_s1 = 1'b1, rst_s2 = 1'b1;
    always @(posedge clk_50m or negedge cpu_reset_n) begin
        if (!cpu_reset_n) begin
            rst_s1 <= 1'b1;
            rst_s2 <= 1'b1;
        end else begin
            rst_s1 <= 1'b0;
            rst_s2 <= rst_s1;
        end
    end
    wire sys_rst = rst_s2;

    assign lcd_data  = 8'h00;
    assign lcd_rs    = 1'b0;
    assign lcd_rw    = 1'b0;
    assign lcd_e     = 1'b0;
    assign lcd_guard = 1'b1;
    assign seg_extra = SEG_ACTIVE_LOW;

    localparam integer HB_MAX = (CLK_FREQ_HZ / 2) - 1;
    reg [24:0] hb_cnt;
    reg        hb_led;
    always @(posedge clk_50m) begin
        if (sys_rst) begin
            hb_cnt <= 25'd0;
            hb_led <= 1'b0;
        end else if (hb_cnt >= HB_MAX[24:0]) begin
            hb_cnt <= 25'd0;
            hb_led <= ~hb_led;
        end else begin
            hb_cnt <= hb_cnt + 25'd1;
        end
    end

    wire [3:0] pb_norm = PB_ACTIVE_LOW ? ~pb : pb;
    wire [7:0] led_int = {hb_led, pb_norm[2:0], sw};
    assign led = LED_ACTIVE_LOW ? ~led_int : led_int;

    seg7_display #(
        .CLK_FREQ_HZ    (CLK_FREQ_HZ),
        .SEG_ACTIVE_LOW (SEG_ACTIVE_LOW),
        .DIG_ACTIVE_LOW (DIG_ACTIVE_LOW)
    ) u_seg7_test (
        .clk           (clk_50m),
        .rst           (sys_rst),
        .page_next     (1'b0),
        .pc            (8'h12),
        .acc           (8'h34),
        .r0            (8'h56),
        .r1            (8'h78),
        .last_ram_addr (8'h30),
        .last_ram_data (8'hAB),
        .seg           (seg),
        .dig           (dig)
    );

endmodule
