module seg7_display #(
    parameter integer CLK_FREQ_HZ    = 50_000_000,
    parameter         SEG_ACTIVE_LOW = 1'b1,
    parameter         DIG_ACTIVE_LOW = 1'b1
) (
    input  wire       clk,
    input  wire       rst,
    input  wire       page_next,
    input  wire [7:0] pc,
    input  wire [7:0] acc,
    input  wire [7:0] r0,
    input  wire [7:0] r1,
    input  wire [7:0] last_ram_addr,
    input  wire [7:0] last_ram_data,
    output wire [7:0] seg,
    output wire [3:0] dig
);

    localparam integer SCAN_MAX = (CLK_FREQ_HZ >= 4000) ? ((CLK_FREQ_HZ / 1000) - 1) : 3;

    reg [1:0]  page;
    reg [15:0] scan_cnt;
    reg [1:0]  digit_sel;

    always @(posedge clk) begin
        if (rst) begin
            page      <= 2'd0;
            scan_cnt  <= 16'd0;
            digit_sel <= 2'd0;
        end else begin
            if (page_next) begin
                if (page == 2'd2)
                    page <= 2'd0;
                else
                    page <= page + 2'd1;
            end

            if (scan_cnt >= SCAN_MAX[15:0]) begin
                scan_cnt  <= 16'd0;
                digit_sel <= digit_sel + 2'd1;
            end else begin
                scan_cnt <= scan_cnt + 16'd1;
            end
        end
    end

    reg [15:0] disp_val;
    always @(*) begin
        case (page)
            2'd0:    disp_val = {pc, acc};
            2'd1:    disp_val = {r0, r1};
            2'd2:    disp_val = {last_ram_addr, last_ram_data};
            default: disp_val = {pc, acc};
        endcase
    end

    reg [3:0] nibble;
    reg [3:0] dig_on;
    reg       dp_on;

    always @(*) begin
        case (digit_sel)
            2'd0: begin
                nibble = disp_val[15:12];
                dig_on = 4'b0001;
                dp_on  = (page == 2'd0);
            end
            2'd1: begin
                nibble = disp_val[11:8];
                dig_on = 4'b0010;
                dp_on  = (page == 2'd1);
            end
            2'd2: begin
                nibble = disp_val[7:4];
                dig_on = 4'b0100;
                dp_on  = (page == 2'd2);
            end
            default: begin
                nibble = disp_val[3:0];
                dig_on = 4'b1000;
                dp_on  = 1'b0;
            end
        endcase
    end

    // hex to 7-segment
    reg [6:0] seg_ag;
    always @(*) begin
        case (nibble)
            4'h0: seg_ag = 7'b0111111;
            4'h1: seg_ag = 7'b0000110;
            4'h2: seg_ag = 7'b1011011;
            4'h3: seg_ag = 7'b1001111;
            4'h4: seg_ag = 7'b1100110;
            4'h5: seg_ag = 7'b1101101;
            4'h6: seg_ag = 7'b1111101;
            4'h7: seg_ag = 7'b0000111;
            4'h8: seg_ag = 7'b1111111;
            4'h9: seg_ag = 7'b1101111;
            4'hA: seg_ag = 7'b1110111;
            4'hB: seg_ag = 7'b1111100;
            4'hC: seg_ag = 7'b0111001;
            4'hD: seg_ag = 7'b1011110;
            4'hE: seg_ag = 7'b1111001;
            4'hF: seg_ag = 7'b1110001;
            default: seg_ag = 7'b0000000;
        endcase
    end

    wire [7:0] seg_on = {dp_on, seg_ag};
    assign seg = SEG_ACTIVE_LOW ? ~seg_on : seg_on;
    assign dig = DIG_ACTIVE_LOW ? ~dig_on : dig_on;

endmodule
