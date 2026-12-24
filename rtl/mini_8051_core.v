module mini_8051_core (
    input  wire       clk,
    input  wire       rst,
    input  wire       step_en,
    input  wire [7:0] start_pc,

    output reg  [7:0] rom_addr,
    input  wire [7:0] rom_data,

    output reg  [7:0] pc,
    output reg  [7:0] acc,
    output reg  [7:0] r0,
    output reg  [7:0] r1,
    output reg  [7:0] last_ram_addr,
    output reg  [7:0] last_ram_data,
    output reg  [7:0] ir,
    output reg  [7:0] operand,
    output reg        unk_op,

    output reg        flag_cy,
    output reg        flag_ac,
    output reg        flag_ov,
    output wire       flag_p,
    output wire       flag_z,

    output wire       phase_fetch,
    output wire       phase_decode,
    output wire       phase_exec
);

    // opcodes
    localparam [7:0] OP_NOP        = 8'h00;
    localparam [7:0] OP_INC_A      = 8'h04;
    localparam [7:0] OP_RL_A       = 8'h23;
    localparam [7:0] OP_ADD_A_IMM  = 8'h24;
    localparam [7:0] OP_ADD_A_R0   = 8'h28;
    localparam [7:0] OP_ANL_A_IMM  = 8'h54;
    localparam [7:0] OP_JZ_REL     = 8'h60;
    localparam [7:0] OP_MOV_A_IMM  = 8'h74;
    localparam [7:0] OP_MOV_R0_IMM = 8'h78;
    localparam [7:0] OP_MOV_R1_IMM = 8'h79;
    localparam [7:0] OP_SJMP_REL   = 8'h80;
    localparam [7:0] OP_SUBB_A_R1  = 8'h99;
    localparam [7:0] OP_CLR_C      = 8'hC3;
    localparam [7:0] OP_DJNZ_R0    = 8'hD8;
    localparam [7:0] OP_MOV_A_DIR  = 8'hE5;
    localparam [7:0] OP_MOV_DIR_A  = 8'hF5;

    localparam [2:0] S_FETCH_OP_ADDR  = 3'd0;
    localparam [2:0] S_FETCH_OP_WAIT  = 3'd1;
    localparam [2:0] S_FETCH_IMM_WAIT = 3'd2;
    localparam [2:0] S_FETCH_HOLD     = 3'd3;
    localparam [2:0] S_DECODE_HOLD    = 3'd4;
    localparam [2:0] S_EXEC_RUN       = 3'd5;
    localparam [2:0] S_EXEC_HOLD      = 3'd6;

    reg [2:0] state;

    // internal RAM 30H-3FH
    reg [7:0] ram [0:15];
    integer i;

    assign flag_p = ^acc;
    assign flag_z = (acc == 8'h00);

    assign phase_fetch  = (state == S_FETCH_OP_ADDR)  ||
                          (state == S_FETCH_OP_WAIT)  ||
                          (state == S_FETCH_IMM_WAIT) ||
                          (state == S_FETCH_HOLD);
    assign phase_decode = (state == S_DECODE_HOLD);
    assign phase_exec   = (state == S_EXEC_RUN) || (state == S_EXEC_HOLD);

    always @(*) begin
        if (state == S_FETCH_OP_WAIT)
            rom_addr = pc + 8'd1;
        else
            rom_addr = pc;
    end

    always @(*) begin
        case (ir)
            OP_NOP, OP_INC_A, OP_RL_A, OP_ADD_A_IMM, OP_ADD_A_R0,
            OP_ANL_A_IMM, OP_JZ_REL, OP_MOV_A_IMM, OP_MOV_R0_IMM,
            OP_MOV_R1_IMM, OP_SJMP_REL, OP_SUBB_A_R1, OP_CLR_C,
            OP_DJNZ_R0, OP_MOV_A_DIR, OP_MOV_DIR_A:
                unk_op = 1'b0;
            default:
                unk_op = 1'b1;
        endcase
    end

    // ADD / SUBB flags
    wire [7:0] add_b     = (ir == OP_ADD_A_IMM) ? operand : r0;
    wire [8:0] add_sum9  = {1'b0, acc}      + {1'b0, add_b};
    wire [7:0] add_low7  = {1'b0, acc[6:0]} + {1'b0, add_b[6:0]};
    wire [4:0] add_low4  = {1'b0, acc[3:0]} + {1'b0, add_b[3:0]};
    wire       add_cy    = add_sum9[8];
    wire       add_ac    = add_low4[4];
    wire       add_ov    = add_low7[7] ^ add_sum9[8];

    wire [8:0] sub_diff9 = {1'b0, acc}      - {1'b0, r1}      - {8'd0, flag_cy};
    wire [7:0] sub_low7  = {1'b0, acc[6:0]} - {1'b0, r1[6:0]} - {7'd0, flag_cy};
    wire [4:0] sub_low4  = {1'b0, acc[3:0]} - {1'b0, r1[3:0]} - {4'd0, flag_cy};
    wire       sub_cy    = sub_diff9[8];
    wire       sub_ac    = sub_low4[4];
    wire       sub_ov    = sub_low7[7] ^ sub_diff9[8];

    wire       dir_in_ram = (operand[7:4] == 4'h3);
    wire [3:0] ram_idx    = operand[3:0];

    always @(posedge clk) begin
        if (rst) begin
            state         <= S_FETCH_OP_ADDR;
            pc            <= start_pc;
            acc           <= 8'h00;
            r0            <= 8'h00;
            r1            <= 8'h00;
            ir            <= 8'h00;
            operand       <= 8'h00;
            flag_cy       <= 1'b0;
            flag_ac       <= 1'b0;
            flag_ov       <= 1'b0;
            last_ram_addr <= 8'h30;
            last_ram_data <= 8'h00;
            for (i = 0; i < 16; i = i + 1)
                ram[i] <= 8'h00;
        end else begin
            case (state)
                S_FETCH_OP_ADDR: begin
                    state <= S_FETCH_OP_WAIT;
                end

                S_FETCH_OP_WAIT: begin
                    ir    <= rom_data;
                    state <= S_FETCH_IMM_WAIT;
                end

                S_FETCH_IMM_WAIT: begin
                    operand <= rom_data;
                    state   <= S_FETCH_HOLD;
                end

                S_FETCH_HOLD: begin
                    if (step_en)
                        state <= S_DECODE_HOLD;
                end

                S_DECODE_HOLD: begin
                    if (step_en)
                        state <= S_EXEC_RUN;
                end

                S_EXEC_RUN: begin
                    case (ir)
                        OP_NOP: begin
                            pc <= pc + 8'd1;
                        end

                        OP_MOV_A_IMM: begin
                            acc <= operand;
                            pc  <= pc + 8'd2;
                        end

                        OP_MOV_R0_IMM: begin
                            r0 <= operand;
                            pc <= pc + 8'd2;
                        end

                        OP_MOV_R1_IMM: begin
                            r1 <= operand;
                            pc <= pc + 8'd2;
                        end

                        OP_MOV_DIR_A: begin
                            if (dir_in_ram) begin
                                ram[ram_idx]  <= acc;
                                last_ram_addr <= operand;
                                last_ram_data <= acc;
                            end
                            pc <= pc + 8'd2;
                        end

                        OP_MOV_A_DIR: begin
                            if (dir_in_ram) begin
                                acc           <= ram[ram_idx];
                                last_ram_addr <= operand;
                                last_ram_data <= ram[ram_idx];
                            end else begin
                                acc <= 8'h00;
                            end
                            pc <= pc + 8'd2;
                        end

                        OP_ADD_A_IMM: begin
                            acc     <= add_sum9[7:0];
                            flag_cy <= add_cy;
                            flag_ac <= add_ac;
                            flag_ov <= add_ov;
                            pc      <= pc + 8'd2;
                        end

                        OP_ADD_A_R0: begin
                            acc     <= add_sum9[7:0];
                            flag_cy <= add_cy;
                            flag_ac <= add_ac;
                            flag_ov <= add_ov;
                            pc      <= pc + 8'd1;
                        end

                        OP_SUBB_A_R1: begin
                            acc     <= sub_diff9[7:0];
                            flag_cy <= sub_cy;
                            flag_ac <= sub_ac;
                            flag_ov <= sub_ov;
                            pc      <= pc + 8'd1;
                        end

                        OP_CLR_C: begin
                            flag_cy <= 1'b0;
                            pc      <= pc + 8'd1;
                        end

                        OP_INC_A: begin
                            acc <= acc + 8'd1;
                            pc  <= pc + 8'd1;
                        end

                        OP_ANL_A_IMM: begin
                            acc <= acc & operand;
                            pc  <= pc + 8'd2;
                        end

                        OP_RL_A: begin
                            acc <= {acc[6:0], acc[7]};
                            pc  <= pc + 8'd1;
                        end

                        OP_SJMP_REL: begin
                            pc <= pc + 8'd2 + operand;
                        end

                        OP_JZ_REL: begin
                            if (acc == 8'h00)
                                pc <= pc + 8'd2 + operand;
                            else
                                pc <= pc + 8'd2;
                        end

                        OP_DJNZ_R0: begin
                            r0 <= r0 - 8'd1;
                            if (r0 != 8'd1)
                                pc <= pc + 8'd2 + operand;
                            else
                                pc <= pc + 8'd2;
                        end

                        default: begin
                            pc <= pc + 8'd1;
                        end
                    endcase
                    state <= S_EXEC_HOLD;
                end

                S_EXEC_HOLD: begin
                    if (step_en)
                        state <= S_FETCH_OP_ADDR;
                end

                default: begin
                    state <= S_FETCH_OP_ADDR;
                end
            endcase
        end
    end

endmodule
