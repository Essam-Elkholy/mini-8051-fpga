module lcd_controller #(
    parameter integer CLK_FREQ_HZ = 50_000_000
) (
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] ir,
    input  wire [7:0] operand,
    input  wire       unk_op,
    input  wire [7:0] acc,
    input  wire [7:0] r0,
    input  wire [7:0] pc,
    output reg  [7:0] lcd_data,
    output reg        lcd_rs,
    output wire       lcd_rw,
    output reg        lcd_e
);

    localparam integer CYC_1US   = (CLK_FREQ_HZ >= 1_000_000) ? (CLK_FREQ_HZ / 1_000_000) : 1;
    localparam integer CYC_2US   = CYC_1US * 2;
    localparam integer CYC_100US = (CLK_FREQ_HZ >= 10_000)    ? (CLK_FREQ_HZ / 10_000)    : 2;
    localparam integer CYC_2MS   = (CLK_FREQ_HZ >= 500)       ? (CLK_FREQ_HZ / 500)       : 4;
    localparam integer CYC_5MS   = (CLK_FREQ_HZ >= 200)       ? (CLK_FREQ_HZ / 200)       : 6;
    localparam integer CYC_20MS  = (CLK_FREQ_HZ >= 50)        ? (CLK_FREQ_HZ / 50)        : 8;
    localparam integer CYC_50MS  = (CLK_FREQ_HZ >= 20)        ? (CLK_FREQ_HZ / 20)        : 10;

    assign lcd_rw = 1'b0;

    function [7:0] hex2ascii;
        input [3:0] nib;
        begin
            if (nib < 4'd10)
                hex2ascii = 8'h30 + {4'd0, nib};
            else
                hex2ascii = 8'h37 + {4'd0, nib};
        end
    endfunction

    function [7:0] get_char;
        input [127:0] line;
        input [3:0]   idx;
        begin
            case (idx)
                4'd0:    get_char = line[127:120];
                4'd1:    get_char = line[119:112];
                4'd2:    get_char = line[111:104];
                4'd3:    get_char = line[103:96];
                4'd4:    get_char = line[95:88];
                4'd5:    get_char = line[87:80];
                4'd6:    get_char = line[79:72];
                4'd7:    get_char = line[71:64];
                4'd8:    get_char = line[63:56];
                4'd9:    get_char = line[55:48];
                4'd10:   get_char = line[47:40];
                4'd11:   get_char = line[39:32];
                4'd12:   get_char = line[31:24];
                4'd13:   get_char = line[23:16];
                4'd14:   get_char = line[15:8];
                default: get_char = line[7:0];
            endcase
        end
    endfunction

    reg [7:0] snap_ir, snap_op, snap_acc, snap_r0, snap_pc;
    reg       snap_unk;

    wire [7:0] ir_hi  = hex2ascii(snap_ir[7:4]);
    wire [7:0] ir_lo  = hex2ascii(snap_ir[3:0]);
    wire [7:0] op_hi  = hex2ascii(snap_op[7:4]);
    wire [7:0] op_lo  = hex2ascii(snap_op[3:0]);
    wire [7:0] acc_hi = hex2ascii(snap_acc[7:4]);
    wire [7:0] acc_lo = hex2ascii(snap_acc[3:0]);
    wire [7:0] r0_hi  = hex2ascii(snap_r0[7:4]);
    wire [7:0] r0_lo  = hex2ascii(snap_r0[3:0]);
    wire [7:0] pc_hi  = hex2ascii(snap_pc[7:4]);
    wire [7:0] pc_lo  = hex2ascii(snap_pc[3:0]);

    // first line: current instruction
    reg [127:0] line1;
    always @(*) begin
        if (snap_unk) begin
            line1 = {"UNK OP ", ir_hi, ir_lo, "       "};
        end else begin
            case (snap_ir)
                8'h00:   line1 = "NOP             ";
                8'h74:   line1 = {"MOV A,#",  op_hi, op_lo, "       "};
                8'h78:   line1 = {"MOV R0,#", op_hi, op_lo, "      "};
                8'h79:   line1 = {"MOV R1,#", op_hi, op_lo, "      "};
                8'hF5:   line1 = {"MOV ",     op_hi, op_lo, "H,A       "};
                8'hE5:   line1 = {"MOV A,",   op_hi, op_lo, "H       "};
                8'h24:   line1 = {"ADD A,#",  op_hi, op_lo, "       "};
                8'h28:   line1 = "ADD A,R0        ";
                8'h99:   line1 = "SUBB A,R1       ";
                8'hC3:   line1 = "CLR C           ";
                8'h04:   line1 = "INC A           ";
                8'h54:   line1 = {"ANL A,#",  op_hi, op_lo, "       "};
                8'h23:   line1 = "RL A            ";
                8'h80:   line1 = {"SJMP ",    op_hi, op_lo, "         "};
                8'h60:   line1 = {"JZ ",      op_hi, op_lo, "           "};
                8'hD8:   line1 = {"DJNZ R0,", op_hi, op_lo, "      "};
                default: line1 = {"UNK OP ",  ir_hi, ir_lo, "       "};
            endcase
        end
    end

    wire [127:0] line2 = {"A:", acc_hi, acc_lo, " R0:", r0_hi, r0_lo, " PC:", pc_hi, pc_lo};

    localparam [2:0] M_PWR_WAIT = 3'd0;
    localparam [2:0] M_INIT     = 3'd1;
    localparam [2:0] M_SNAP     = 3'd2;
    localparam [2:0] M_L1_ADDR  = 3'd3;
    localparam [2:0] M_L1_DATA  = 3'd4;
    localparam [2:0] M_L2_ADDR  = 3'd5;
    localparam [2:0] M_L2_DATA  = 3'd6;

    localparam [2:0] TX_IDLE  = 3'd0;
    localparam [2:0] TX_SETUP = 3'd1;
    localparam [2:0] TX_EN_HI = 3'd2;
    localparam [2:0] TX_HOLD  = 3'd3;
    localparam [2:0] TX_WAIT  = 3'd4;

    reg [2:0]  m_state;
    reg [2:0]  tx_state;
    reg [2:0]  init_step;
    reg [3:0]  char_idx;
    reg [22:0] timer;
    reg [22:0] post_wait;

    always @(posedge clk) begin
        if (rst) begin
            m_state   <= M_PWR_WAIT;
            tx_state  <= TX_IDLE;
            init_step <= 3'd0;
            char_idx  <= 4'd0;
            timer     <= CYC_50MS[22:0];
            post_wait <= 23'd0;
            lcd_data  <= 8'h00;
            lcd_rs    <= 1'b0;
            lcd_e     <= 1'b0;
            snap_ir   <= 8'h00;
            snap_op   <= 8'h00;
            snap_unk  <= 1'b0;
            snap_acc  <= 8'h00;
            snap_r0   <= 8'h00;
            snap_pc   <= 8'h00;
        end else if (tx_state != TX_IDLE) begin
            case (tx_state)
                TX_SETUP: begin
                    if (timer == 23'd0) begin
                        lcd_e    <= 1'b1;
                        timer    <= CYC_2US[22:0];
                        tx_state <= TX_EN_HI;
                    end else begin
                        timer <= timer - 23'd1;
                    end
                end
                TX_EN_HI: begin
                    if (timer == 23'd0) begin
                        lcd_e    <= 1'b0;
                        timer    <= CYC_1US[22:0];
                        tx_state <= TX_HOLD;
                    end else begin
                        timer <= timer - 23'd1;
                    end
                end
                TX_HOLD: begin
                    if (timer == 23'd0) begin
                        timer    <= post_wait;
                        tx_state <= TX_WAIT;
                    end else begin
                        timer <= timer - 23'd1;
                    end
                end
                TX_WAIT: begin
                    if (timer == 23'd0)
                        tx_state <= TX_IDLE;
                    else
                        timer <= timer - 23'd1;
                end
                default: tx_state <= TX_IDLE;
            endcase
        end else begin
            case (m_state)
                M_PWR_WAIT: begin
                    if (timer == 23'd0) begin
                        init_step <= 3'd0;
                        m_state   <= M_INIT;
                    end else begin
                        timer <= timer - 23'd1;
                    end
                end

                M_INIT: begin
                    lcd_rs   <= 1'b0;
                    timer    <= CYC_1US[22:0];
                    tx_state <= TX_SETUP;
                    case (init_step)
                        3'd0: begin lcd_data <= 8'h38; post_wait <= CYC_5MS[22:0];   init_step <= 3'd1; end
                        3'd1: begin lcd_data <= 8'h38; post_wait <= CYC_100US[22:0]; init_step <= 3'd2; end
                        3'd2: begin lcd_data <= 8'h38; post_wait <= CYC_100US[22:0]; init_step <= 3'd3; end
                        3'd3: begin lcd_data <= 8'h0C; post_wait <= CYC_100US[22:0]; init_step <= 3'd4; end
                        3'd4: begin lcd_data <= 8'h01; post_wait <= CYC_2MS[22:0];   init_step <= 3'd5; end
                        default: begin
                            lcd_data  <= 8'h06;
                            post_wait <= CYC_100US[22:0];
                            m_state   <= M_SNAP;
                        end
                    endcase
                end

                M_SNAP: begin
                    snap_ir  <= ir;
                    snap_op  <= operand;
                    snap_unk <= unk_op;
                    snap_acc <= acc;
                    snap_r0  <= r0;
                    snap_pc  <= pc;
                    m_state  <= M_L1_ADDR;
                end

                M_L1_ADDR: begin
                    lcd_rs    <= 1'b0;
                    lcd_data  <= 8'h80;
                    timer     <= CYC_1US[22:0];
                    post_wait <= CYC_100US[22:0];
                    tx_state  <= TX_SETUP;
                    char_idx  <= 4'd0;
                    m_state   <= M_L1_DATA;
                end

                M_L1_DATA: begin
                    lcd_rs    <= 1'b1;
                    lcd_data  <= get_char(line1, char_idx);
                    timer     <= CYC_1US[22:0];
                    post_wait <= CYC_100US[22:0];
                    tx_state  <= TX_SETUP;
                    if (char_idx == 4'd15)
                        m_state <= M_L2_ADDR;
                    else
                        char_idx <= char_idx + 4'd1;
                end

                M_L2_ADDR: begin
                    lcd_rs    <= 1'b0;
                    lcd_data  <= 8'hC0;
                    timer     <= CYC_1US[22:0];
                    post_wait <= CYC_100US[22:0];
                    tx_state  <= TX_SETUP;
                    char_idx  <= 4'd0;
                    m_state   <= M_L2_DATA;
                end

                M_L2_DATA: begin
                    lcd_rs   <= 1'b1;
                    lcd_data <= get_char(line2, char_idx);
                    timer    <= CYC_1US[22:0];
                    tx_state <= TX_SETUP;
                    if (char_idx == 4'd15) begin
                        post_wait <= CYC_20MS[22:0];
                        m_state   <= M_SNAP;
                    end else begin
                        post_wait <= CYC_100US[22:0];
                        char_idx  <= char_idx + 4'd1;
                    end
                end

                default: m_state <= M_PWR_WAIT;
            endcase
        end
    end

endmodule
