module top
    import tartaruga_pkg::*;
(
    input logic clk_i,
    input logic rstn_i,
    input bus32_t reset_pc_i,
    output logic commit_valid_o,
    output logic execution_succeeded_o
);

    datapath datapath_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .reset_pc_i(reset_pc_i),
        .commit_valid_o(commit_valid_o),
        .execution_succeeded_o(execution_succeeded_o)
    );

endmodule
