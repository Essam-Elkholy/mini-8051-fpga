module lcd_test #(
    parameter integer CLK_FREQ_HZ    = 50_000_000,
    parameter         LED_ACTIVE_LOW = 1'b1,
    parameter         SEG_ACTIVE_LOW = 1'b1,
    parameter         DIG_ACTIVE_LOW = 1'b1
) (
    input  wire       clk_50m,
    input  wire       cpu_reset_n,
    input  wire [3:0] pb,
    input  wire [3:0] sw,
    output wire [7:0] led,
    output wire [7:0] seg,
    output wire [3:0] dig,
    output wire       seg_extra,
    output reg  [7:0] lcd_data,
    output reg        lcd_rs,
    output wire       lcd_rw,
    output reg        lcd_e,
    output wire       lcd_guard
);

    localparam integer CYC_1US   = CLK_FREQ_HZ / 1_000_000;
    localparam integer CYC_2US   = CYC_1US * 2;
    localparam integer CYC_100US = CLK_FREQ_HZ / 10_000;
    localparam integer CYC_2MS   = CLK_FREQ_HZ / 500;
    localparam integer CYC_5MS   = CLK_FREQ_HZ / 200;
    localparam integer CYC_50MS  = CLK_FREQ_HZ / 20;
    localparam integer HB_MAX    = (CLK_FREQ_HZ / 2) - 1;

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

    assign lcd_rw    = 1'b0;
    assign lcd_guard = 1'b1;
    assign seg       = {8{SEG_ACTIVE_LOW}};
    assign dig       = {4{DIG_ACTIVE_LOW}};
    assign seg_extra = SEG_ACTIVE_LOW;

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
    assign led = LED_ACTIVE_LOW ? ~{7'b0, hb_led} : {7'b0, hb_led};

    reg [5:0]  step;
    reg [8:0]  rom_word;
    reg [22:0] post_dly;

    always @(*) begin
        post_dly = CYC_100US[22:0];
        case (step)
            6'd0:  begin rom_word = {1'b0, 8'h38}; post_dly = CYC_5MS[22:0]; end
            6'd1:  rom_word = {1'b0, 8'h38};
            6'd2:  rom_word = {1'b0, 8'h38};
            6'd3:  rom_word = {1'b0, 8'h0C};
            6'd4:  begin rom_word = {1'b0, 8'h01}; post_dly = CYC_2MS[22:0]; end
            6'd5:  rom_word = {1'b0, 8'h06};
            6'd6:  rom_word = {1'b0, 8'h80};
            6'd7:  rom_word = {1'b1, "M"};
            6'd8:  rom_word = {1'b1, "I"};
            6'd9:  rom_word = {1'b1, "N"};
            6'd10: rom_word = {1'b1, "I"};
            6'd11: rom_word = {1'b1, " "};
            6'd12: rom_word = {1'b1, "8"};
            6'd13: rom_word = {1'b1, "0"};
            6'd14: rom_word = {1'b1, "5"};
            6'd15: rom_word = {1'b1, "1"};
            6'd16: rom_word = {1'b1, " "};
            6'd17: rom_word = {1'b1, "O"};
            6'd18: rom_word = {1'b1, "K"};
            6'd19: rom_word = {1'b1, " "};
            6'd20: rom_word = {1'b1, " "};
            6'd21: rom_word = {1'b1, " "};
            6'd22: rom_word = {1'b1, " "};
            6'd23: rom_word = {1'b0, 8'hC0};
            6'd24: rom_word = {1'b1, "C"};
            6'd25: rom_word = {1'b1, "Y"};
            6'd26: rom_word = {1'b1, "C"};
            6'd27: rom_word = {1'b1, "L"};
            6'd28: rom_word = {1'b1, "O"};
            6'd29: rom_word = {1'b1, "N"};
            6'd30: rom_word = {1'b1, "E"};
            6'd31: rom_word = {1'b1, " "};
            6'd32: rom_word = {1'b1, "I"};
            6'd33: rom_word = {1'b1, "I"};
            6'd34: rom_word = {1'b1, "I"};
            6'd35: rom_word = {1'b1, " "};
            6'd36: rom_word = {1'b1, "3"};
            6'd37: rom_word = {1'b1, "C"};
            6'd38: rom_word = {1'b1, " "};
            default: rom_word = {1'b1, " "};
        endcase
    end

    localparam [2:0] ST_PWR = 3'd0, ST_SETUP = 3'd1, ST_EN = 3'd2,
                     ST_HLD = 3'd3, ST_WAIT  = 3'd4, ST_DONE = 3'd5;

    reg [2:0]  st;
    reg [22:0] cnt;

    always @(posedge clk_50m) begin
        if (sys_rst) begin
            st       <= ST_PWR;
            step     <= 6'd0;
            cnt      <= CYC_50MS[22:0];
            lcd_rs   <= 1'b0;
            lcd_data <= 8'h00;
            lcd_e    <= 1'b0;
        end else begin
            case (st)
                ST_PWR: begin
                    if (cnt == 23'd0) begin
                        lcd_rs   <= rom_word[8];
                        lcd_data <= rom_word[7:0];
                        cnt      <= CYC_1US[22:0];
                        st       <= ST_SETUP;
                    end else cnt <= cnt - 23'd1;
                end
                ST_SETUP: begin
                    if (cnt == 23'd0) begin
                        lcd_e <= 1'b1;
                        cnt   <= CYC_2US[22:0];
                        st    <= ST_EN;
                    end else cnt <= cnt - 23'd1;
                end
                ST_EN: begin
                    if (cnt == 23'd0) begin
                        lcd_e <= 1'b0;
                        cnt   <= CYC_1US[22:0];
                        st    <= ST_HLD;
                    end else cnt <= cnt - 23'd1;
                end
                ST_HLD: begin
                    if (cnt == 23'd0) begin
                        cnt <= post_dly;
                        st  <= ST_WAIT;
                    end else cnt <= cnt - 23'd1;
                end
                ST_WAIT: begin
                    if (cnt == 23'd0) begin
                        if (step == 6'd39) begin
                            st <= ST_DONE;
                        end else begin
                            step <= step + 6'd1;
                            st   <= ST_PWR;
                        end
                    end else cnt <= cnt - 23'd1;
                end
                ST_DONE: st <= ST_DONE;
                default: st <= ST_PWR;
            endcase
        end
    end

endmodule
