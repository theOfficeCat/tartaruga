module mul
    import tartaruga_pkg::*;
    import riscv_pkg::*;
(
    input logic clk_i,
    input logic rstn_i,
    input logic stall_i,
    input logic [2:0] funct3_i,
    input bus32_t data_rs1_i,
    input bus32_t data_rs2_i,
    output bus32_t data_rd_o
);

    logic signed [32:0] lhs, rhs;
    logic [63:0] product;
    bus32_t result;

    // The extra bit lets the same signed multiplier represent unsigned inputs.
    assign lhs = {(funct3_i == F3_MULH || funct3_i == F3_MULHSU) && data_rs1_i[31], data_rs1_i};
    assign rhs = {funct3_i == F3_MULH && data_rs2_i[31], data_rs2_i};
    assign product = lhs * rhs;
    assign result = funct3_i == F3_MUL ? product[31:0] : product[63:32];

    bus32_t [EXE_STAGES_MULT-2:0] delay;

    always_ff @(negedge rstn_i, posedge clk_i) begin
        if (~rstn_i) begin
            delay <= '0;
        end else if (!stall_i) begin
            delay[0] <= result;
            for (int i = 1; i < EXE_STAGES_MULT-1; i++) begin
                delay[i] <= delay[i-1];
            end
        end
    end

    assign data_rd_o = delay[EXE_STAGES_MULT-2];

endmodule
