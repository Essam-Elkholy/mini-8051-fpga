module prog_rom #(
    parameter INIT_FILE = "programs/demo.hex"
) (
    input  wire [7:0] address,
    input  wire       clock,
    output wire [7:0] q
);

`ifdef SIMULATION
    reg [7:0] mem [0:255];
    reg [7:0] q_reg;
    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            mem[i] = 8'h00;

        mem[8'h00] = 8'h00;
        mem[8'h01] = 8'h74; mem[8'h02] = 8'h05;
        mem[8'h03] = 8'h78; mem[8'h04] = 8'h03;
        mem[8'h05] = 8'h79; mem[8'h06] = 8'h04;
        mem[8'h07] = 8'hC3;
        mem[8'h08] = 8'h24; mem[8'h09] = 8'h05;
        mem[8'h0A] = 8'hD8; mem[8'h0B] = 8'hFC;
        mem[8'h0C] = 8'hF5; mem[8'h0D] = 8'h30;
        mem[8'h0E] = 8'h78; mem[8'h0F] = 8'h05;
        mem[8'h10] = 8'h28;
        mem[8'h11] = 8'h99;
        mem[8'h12] = 8'h04;
        mem[8'h13] = 8'h54; mem[8'h14] = 8'h0F;
        mem[8'h15] = 8'h23;
        mem[8'h16] = 8'hF5; mem[8'h17] = 8'h31;
        mem[8'h18] = 8'hE5; mem[8'h19] = 8'h30;
        mem[8'h1A] = 8'h54; mem[8'h1B] = 8'h00;
        mem[8'h1C] = 8'h60; mem[8'h1D] = 8'h02;
        mem[8'h1E] = 8'h74; mem[8'h1F] = 8'hFF;
        mem[8'h20] = 8'hE5; mem[8'h21] = 8'h31;
        mem[8'h22] = 8'h80; mem[8'h23] = 8'hDC;
    end

    always @(posedge clock) begin
        q_reg <= mem[address];
    end

    assign q = q_reg;
`else
    // PROM can be edited from In-System Memory Content Editor
    altsyncram #(
        .address_aclr_a         ("NONE"),
        .clock_enable_input_a   ("BYPASS"),
        .clock_enable_output_a  ("BYPASS"),
        .init_file              (INIT_FILE),
        .intended_device_family ("Cyclone III"),
        .lpm_hint               ("ENABLE_RUNTIME_MOD=YES,INSTANCE_NAME=PROM"),
        .lpm_type               ("altsyncram"),
        .numwords_a             (256),
        .operation_mode         ("ROM"),
        .outdata_aclr_a         ("NONE"),
        .outdata_reg_a          ("UNREGISTERED"),
        .widthad_a              (8),
        .width_a                (8),
        .width_byteena_a        (1)
    ) altsyncram_component (
        .address_a      (address),
        .clock0         (clock),
        .q_a            (q),
        .aclr0          (1'b0),
        .aclr1          (1'b0),
        .address_b      (1'b1),
        .addressstall_a (1'b0),
        .addressstall_b (1'b0),
        .byteena_a      (1'b1),
        .byteena_b      (1'b1),
        .clock1         (1'b1),
        .clocken0       (1'b1),
        .clocken1       (1'b1),
        .clocken2       (1'b1),
        .clocken3       (1'b1),
        .data_a         (8'hFF),
        .data_b         (1'b1),
        .eccstatus      (),
        .q_b            (),
        .rden_a         (1'b1),
        .rden_b         (1'b1),
        .wren_a         (1'b0),
        .wren_b         (1'b0)
    );
`endif

endmodule
