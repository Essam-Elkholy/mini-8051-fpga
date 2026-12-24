module clk_and_buttons #(
    parameter integer CLK_FREQ_HZ   = 50_000_000,
    parameter         PB_ACTIVE_LOW = 1'b1
) (
    input  wire       clk,
    input  wire       rst,
    input  wire [3:0] pb,
    input  wire [3:0] sw,
    output wire       step_en,
    output reg        page_next,
    output wire [3:0] sw_sync
);

    localparam integer CNT_1HZ  = (CLK_FREQ_HZ > 2) ? (CLK_FREQ_HZ - 1)       : 1;
    localparam integer CNT_2HZ  = (CLK_FREQ_HZ > 4) ? ((CLK_FREQ_HZ / 2) - 1) : 1;
    localparam integer DB_LIMIT = (CLK_FREQ_HZ >= 1000) ? (CLK_FREQ_HZ / 50)  : 4;

    reg [3:0] sw_s1, sw_s2;
    reg [1:0] pb_s1, pb_s2;

    wire [1:0] pb_norm = PB_ACTIVE_LOW ? ~pb[1:0] : pb[1:0];

    always @(posedge clk) begin
        sw_s1 <= sw;
        sw_s2 <= sw_s1;
    end

    always @(posedge clk) begin
        if (rst) begin
            pb_s1 <= 2'b00;
            pb_s2 <= 2'b00;
        end else begin
            pb_s1 <= pb_norm;
            pb_s2 <= pb_s1;
        end
    end

    assign sw_sync = sw_s2;

    reg [25:0]  tick_cnt;
    reg         auto_tick;
    wire [25:0] tick_max = sw_sync[1] ? CNT_1HZ[25:0] : CNT_2HZ[25:0];

    always @(posedge clk) begin
        if (rst) begin
            tick_cnt  <= 26'd0;
            auto_tick <= 1'b0;
        end else if (tick_cnt >= tick_max) begin
            tick_cnt  <= 26'd0;
            auto_tick <= 1'b1;
        end else begin
            tick_cnt  <= tick_cnt + 26'd1;
            auto_tick <= 1'b0;
        end
    end

    reg [19:0] db_cnt0, db_cnt1;
    reg        pb0_clean, pb0_prev, pb0_pulse;
    reg        pb1_clean, pb1_prev;

    // button debounce
    always @(posedge clk) begin
        if (rst) begin
            db_cnt0   <= 20'd0;
            pb0_clean <= 1'b0;
            pb0_prev  <= 1'b0;
            pb0_pulse <= 1'b0;

            db_cnt1   <= 20'd0;
            pb1_clean <= 1'b0;
            pb1_prev  <= 1'b0;
            page_next <= 1'b0;
        end else begin
            if (pb_s2[0] == pb0_clean) begin
                db_cnt0 <= 20'd0;
            end else if (db_cnt0 >= DB_LIMIT[19:0]) begin
                pb0_clean <= pb_s2[0];
                db_cnt0   <= 20'd0;
            end else begin
                db_cnt0 <= db_cnt0 + 20'd1;
            end
            pb0_prev  <= pb0_clean;
            pb0_pulse <= pb0_clean & ~pb0_prev;

            if (pb_s2[1] == pb1_clean) begin
                db_cnt1 <= 20'd0;
            end else if (db_cnt1 >= DB_LIMIT[19:0]) begin
                pb1_clean <= pb_s2[1];
                db_cnt1   <= 20'd0;
            end else begin
                db_cnt1 <= db_cnt1 + 20'd1;
            end
            pb1_prev  <= pb1_clean;
            page_next <= pb1_clean & ~pb1_prev;
        end
    end

    assign step_en = sw_sync[0] ? auto_tick : pb0_pulse;

endmodule
