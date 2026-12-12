module regfile
    import tartaruga_pkg::*;
(
    input logic clk_i,
    input logic rstn_i,
    input reg_addr_t addr_rs1_i,
    input reg_addr_t addr_rs2_i,
    input reg_addr_t addr_rd_i,
    input bus32_t data_rd_i,
    input logic write_enable_i,
    output bus32_t data_rs1_o,
    output bus32_t data_rs2_o
);

bus32_t [REG_COUNT-1:0] registers_q;

always_ff @(posedge clk_i, negedge rstn_i) begin
    if (~rstn_i) begin
        registers_q <= '0;
    end else if (write_enable_i && addr_rd_i != '0) begin
        registers_q[addr_rd_i] <= data_rd_i;
    end
end

assign data_rs1_o = registers_q[addr_rs1_i];
assign data_rs2_o = registers_q[addr_rs2_i];

endmodule
