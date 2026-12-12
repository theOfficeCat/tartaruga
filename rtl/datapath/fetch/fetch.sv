module fetch
    import tartaruga_pkg::*;
(
    input logic clk_i,
    input logic rstn_i,
    input bus32_t reset_pc_i,
    input logic taken_branch_i,
    input bus32_t new_pc_i,
    input logic invalidate_icache_i,
    input logic stall_i,
    output bus32_t pc_o,
    output instruction_t instr_o,
    output logic valid_o,
    output int kanata_id_o,
    output logic xcpt_o,
    output xcpt_code_t xcpt_code_o
);
    int kanata_id_counter;

    // PC logic
    bus32_t pc_d, pc_q;
    logic pc_started_q;

    always_ff @(posedge clk_i, negedge rstn_i) begin
        if (~rstn_i) begin
            pc_q <= '0;
            pc_started_q <= 1'b0;
            kanata_id_counter <= 0;
        end
        else if (~stall_i || taken_branch_i) begin
            pc_q <= pc_d;
            pc_started_q <= 1'b1;
            kanata_id_counter <= kanata_id_counter + 1;
        end
    end

    assign kanata_id_o = kanata_id_counter;

    assign pc_d = (taken_branch_i == 1'b1) ? new_pc_i : pc_o + 4;

    assign pc_o = pc_started_q ? pc_q : reset_pc_i;

    bus32_t        mem_pc;
    logic [511:0]  mem_instr_line;

    logic       req_valid;
    logic       req_ready;
    logic       rsp_valid;
    logic       rsp_ready;

    bus32_t     rsp_mem_addr;
    logic       cache_valid;

    assign xcpt_o = pc_o[1:0] != 2'b00 || pc_o >= RAM_LIMIT;
    assign xcpt_code_o = pc_o[1:0] != 2'b00 ? XCPT_INSTR_ADDR_MISALIGNED :
                                             XCPT_INSTR_ACCESS_FAULT;
    assign valid_o = xcpt_o || cache_valid;

    icache icache (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .pc_i(pc_o),
        .fetch_valid_i(!xcpt_o),
        .invalidate_i(invalidate_icache_i),

        .mem_pc_o(mem_pc),
        .req_valid_o(req_valid),
        .req_ready_i(req_ready),
        .mem_instr_line_i(mem_instr_line),
        .rsp_valid_i(rsp_valid),
        .rsp_ready_o(rsp_ready),
        .rsp_mem_addr_i(rsp_mem_addr),

        .instr_o(instr_o),
        .valid_o(cache_valid)
    );

    imem_wrapper imem_wrapper (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .req_valid_i(req_valid),
        .req_ready_o(req_ready),
        .pc_i(mem_pc),
        .rsp_valid_o(rsp_valid),
        .rsp_ready_i(rsp_ready),
        .rsp_mem_addr_o(rsp_mem_addr),
        .instr_line_o(mem_instr_line)
    );

endmodule
