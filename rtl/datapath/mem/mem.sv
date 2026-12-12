module mem
    import tartaruga_pkg::*;
(
    input logic clk_i,
    input logic rstn_i,
    input exe_to_mem_t exe_to_mem_i,
    output mem_to_wb_t mem_to_wb_o,
    output stall_o,

    output rob_idx_t check_alive_o,
    input  logic still_alive_i,

    input logic commited_store_buffer_i,
    input store_buffer_idx_t commited_store_buffer_idx_i,
    input logic [STORE_BUFFER_SIZE-1:0] discard_store_buffer_i,
    output logic stores_empty_o,
    output logic execution_succeeded_o
);

    bus32_t dcache_data_rd;
    logic dcache_ready;
    bus32_t dmem_addr;
    logic dmem_req_valid;
    logic dmem_req_ready;
    logic [127:0] dmem_data_line;
    logic dmem_we;
    logic [127:0] dmem_data_wr;
    logic dmem_rsp_valid;
    logic dmem_rsp_ready;
    bus32_t dmem_rsp_addr;

    logic is_load, is_store, load_instr, store_instr, data_misaligned, data_unmapped;
    assign load_instr = exe_to_mem_i.instr.wb_origin == MEM;
    assign store_instr = exe_to_mem_i.instr.store_to_mem;
    assign data_misaligned = (exe_to_mem_i.instr.mem_size == MEM_WORD &&
                              exe_to_mem_i.result[1:0] != 2'b00) ||
                             (exe_to_mem_i.instr.mem_size == MEM_HALF && exe_to_mem_i.result[0]);
    assign data_unmapped = exe_to_mem_i.result >= RAM_LIMIT &&
                           !(store_instr && exe_to_mem_i.instr.mem_size == MEM_WORD &&
                                            (exe_to_mem_i.result == EXIT_ADDR ||
                                              exe_to_mem_i.result == OUTPUT_ADDR));
    assign is_load = load_instr && exe_to_mem_i.valid && !mem_to_wb_o.instr.xcpt;
    assign is_store = store_instr && exe_to_mem_i.valid && !mem_to_wb_o.instr.xcpt;

    bus32_t dcache_addr;
    bus32_t word_addr;
    assign word_addr = {exe_to_mem_i.result[31:2], 2'b00};

    bus32_t dcache_wr_data;
    bus32_t store_data;
    byte_mask_t access_mask, store_mask, forwarded_mask;
    assign store_data = exe_to_mem_i.data_rs2 << {exe_to_mem_i.result[1:0], 3'b000};

    always_comb begin
        case (exe_to_mem_i.instr.mem_size)
            MEM_BYTE: access_mask = 4'b0001 << exe_to_mem_i.result[1:0];
            MEM_HALF: access_mask = exe_to_mem_i.result[1] ? 4'b1100 : 4'b0011;
            default:  access_mask = 4'b1111;
        endcase
    end

    logic sb_ready;
    logic sb_rsp_valid;
    logic sb_rsp_ready;
    logic mmio_store;

    bus32_t sb_out_addr;
    assign mmio_store = sb_rsp_valid && (sb_out_addr == EXIT_ADDR || sb_out_addr == OUTPUT_ADDR);
    assign sb_rsp_ready = mmio_store || dcache_ready;

    logic request_to_dcache;
    assign request_to_dcache = (is_load && !bypass_from_sb) || mem_we;

    logic mem_we;
    assign mem_we = sb_rsp_valid && !mmio_store;

    logic bypass_from_sb;
    bus32_t data_from_sb;
    assign bypass_from_sb = (forwarded_mask & access_mask) == access_mask;

    logic is_collision;
    assign is_collision = is_load && mem_we && !bypass_from_sb;

    assign dcache_addr = mem_we ? sb_out_addr : word_addr;

    store_buffer store_buffer_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .data_i(store_data),
        .byte_mask_i(access_mask),
        .addr_i(word_addr),
        .load_i(is_load),
        .byte_mask_rd_o(forwarded_mask),
        .data_rd_o(data_from_sb),
        .req_valid_i(is_store && still_alive_i),
        .req_ready_o(sb_ready),
        .rsp_valid_o(sb_rsp_valid),
        .rsp_ready_i(sb_rsp_ready),
        .addr_o(sb_out_addr),
        .data_wr_o(dcache_wr_data),
        .byte_mask_wr_o(store_mask),
        .empty_o(stores_empty_o),
        .store_buffer_idx_o(mem_to_wb_o.store_buffer_idx),
        .store_buffer_commit_i(commited_store_buffer_i),
        .store_buffer_idx_commit_i(commited_store_buffer_idx_i),
        .store_buffer_discard_i(discard_store_buffer_i)
    );


    dcache dcache_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .addr_i(dcache_addr),
        .data_wr_i(dcache_wr_data),
        .byte_mask_i(store_mask),
        .we_i(mem_we),
        .valid_i(request_to_dcache),
        .data_rd_o(dcache_data_rd),
        .ready_o(dcache_ready),
        .mem_addr_o(dmem_addr),
        .mem_req_valid_o(dmem_req_valid),
        .mem_req_ready_i(dmem_req_ready),
        .mem_data_line_i(dmem_data_line),
        .mem_we_o(dmem_we),
        .mem_data_wr_o(dmem_data_wr),
        .mem_rsp_valid_i(dmem_rsp_valid),
        .mem_rsp_ready_o(dmem_rsp_ready),
        .mem_rsp_addr_i(dmem_rsp_addr)
    );

    dmem_wrapper dmem_wrapper_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .req_valid_i(dmem_req_valid),
        .req_ready_o(dmem_req_ready),
        .addr_i(dmem_addr),
        .we_i(dmem_we),
        .data_wr_i(dmem_data_wr),
        .rsp_valid_o(dmem_rsp_valid),
        .rsp_ready_i(dmem_rsp_ready),
        .rsp_mem_addr_o(dmem_rsp_addr),
        .data_line_o(dmem_data_line)
    );

    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            execution_succeeded_o <= 1'b0;
        end else if (mmio_store && sb_out_addr == EXIT_ADDR) begin
            if (dcache_wr_data == 32'h1) begin
                execution_succeeded_o <= 1'b1;
                $display("Execution succeeded");
                $finish();
            end
            else if (dcache_wr_data == 32'h2) begin
                $display("Execution failed");
                $finish();
            end
            else begin
                $display("Error");
                $finish();
            end
        end else if (mmio_store && sb_out_addr == OUTPUT_ADDR) begin
            $display("Output: %d", dcache_wr_data);
        end
    end

    always_comb begin
        mem_to_wb_o.instr = exe_to_mem_i.instr;
        if (!exe_to_mem_i.instr.xcpt && (load_instr || store_instr)) begin
            if (data_misaligned) begin
                mem_to_wb_o.instr.xcpt = 1'b1;
                mem_to_wb_o.instr.xcpt_code = load_instr ? XCPT_LOAD_ADDR_MISALIGNED :
                                                          XCPT_STORE_ADDR_MISALIGNED;
            end else if (data_unmapped) begin
                mem_to_wb_o.instr.xcpt = 1'b1;
                mem_to_wb_o.instr.xcpt_code = load_instr ? XCPT_LOAD_ACCESS_FAULT :
                                                          XCPT_STORE_ACCESS_FAULT;
            end
            mem_to_wb_o.instr.mtval = exe_to_mem_i.result;
        end
    end

    logic valid_no_mem;
    logic valid_store;
    logic valid_load;

    assign valid_no_mem = exe_to_mem_i.valid && !is_load && !is_store;
    assign valid_store  = is_store && sb_ready;

    //assign valid_load   = exe_to_mem_i.valid && (exe_to_mem_i.instr.wb_origin == MEM) && dcache_ready;

    logic valid_load_bypass;
    assign valid_load_bypass = is_load && bypass_from_sb;

    logic valid_load_dcache;
    assign valid_load_dcache = is_load && dcache_ready && !bypass_from_sb && !is_collision;

    assign valid_load = valid_load_bypass || valid_load_dcache;

    assign mem_to_wb_o.valid = valid_no_mem || valid_load || valid_store;
    assign mem_to_wb_o.branch_taken = exe_to_mem_i.branch_taken || exe_to_mem_i.instr.is_fence_i;
    assign mem_to_wb_o.branched_pc = exe_to_mem_i.instr.is_fence_i ? exe_to_mem_i.instr.pc + 4 :
                                    exe_to_mem_i.branch_taken ? exe_to_mem_i.result : '0;

    assign stall_o = (is_load && !valid_load) || (is_store && !sb_ready);

    bus32_t load_word;
    logic [15:0] load_half;
    logic [7:0] load_byte;
    assign load_word = merge_bytes(dcache_data_rd, data_from_sb, forwarded_mask);
    assign load_half = load_word[16 * exe_to_mem_i.result[1] +: 16];
    assign load_byte = load_half[8 * exe_to_mem_i.result[0] +: 8];

    always_comb begin
        case (exe_to_mem_i.instr.wb_origin)
            ALU: begin
                mem_to_wb_o.result = exe_to_mem_i.result;
            end
            MEM: begin
                case (exe_to_mem_i.instr.mem_size)
                    MEM_BYTE: mem_to_wb_o.result =
                        {{24{!exe_to_mem_i.instr.load_unsigned && load_byte[7]}}, load_byte};
                    MEM_HALF: mem_to_wb_o.result =
                        {{16{!exe_to_mem_i.instr.load_unsigned && load_half[15]}}, load_half};
                    default: mem_to_wb_o.result = load_word;
                endcase
            end
            PC_4: begin
                mem_to_wb_o.result = exe_to_mem_i.instr.pc + 4;
            end
            default: begin
                mem_to_wb_o.result = '0;
            end
        endcase
    end

    assign check_alive_o = exe_to_mem_i.instr.rob_idx;

endmodule
