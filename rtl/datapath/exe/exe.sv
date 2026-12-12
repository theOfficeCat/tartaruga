module exe
    import tartaruga_pkg::*;
(
    input logic clk_i,
    input logic rstn_i,
    input logic flush_i,
    input logic stall_i,
    input decode_to_exe_t decode_to_exe_i,
    input reg_addr_t rs1_decoded,
    input reg_addr_t rs2_decoded,
    output exe_to_mem_t exe_to_mem_o,
    output logic stall_o
);

    // Metadata pipe to also detect collisions
    decode_to_exe_t exe_pipe_q [MAX_EXE_STAGES - 1:0];
    decode_to_exe_t exe_pipe_d [MAX_EXE_STAGES - 1:0];

    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (~rstn_i || flush_i) begin
            for (int i = 0; i < MAX_EXE_STAGES; ++i) begin
                exe_pipe_q[i] <= NOP_INSTR;
            end
        end else if (!stall_i) begin
            for (int i = 0; i < MAX_EXE_STAGES; ++i) begin
                exe_pipe_q[i] <= exe_pipe_d[i];
            end
        end
    end

    always_comb begin
        stall_o = 1'b0; // By default there is no collision
        for (int i = 1; i < MAX_EXE_STAGES; ++i) begin
            exe_pipe_d[i] = exe_pipe_q[i-1];

        end

        exe_pipe_d[0] = NOP_INSTR;

        if (decode_to_exe_i.valid) begin
            if (exe_pipe_d[MAX_EXE_STAGES - decode_to_exe_i.instr.exe_stages].valid) begin
                stall_o = 1'b1;
            end else begin
                exe_pipe_d[MAX_EXE_STAGES - decode_to_exe_i.instr.exe_stages] = decode_to_exe_i;
            end
        end
    end

    reg_addr_t rs1_d, rs2_d;

    bus32_t alu_data_rs1;
    bus32_t alu_data_rs2;

    assign alu_data_rs1 = (decode_to_exe_i.instr.rs1_or_pc == RS1) ? decode_to_exe_i.data_rs1 : decode_to_exe_i.instr.pc;
    assign alu_data_rs2 = (decode_to_exe_i.instr.rs2_or_imm == RS2) ? decode_to_exe_i.data_rs2 : decode_to_exe_i.immediate;

    bus32_t res_alu, res_mul;

    alu alu_inst(
        .data_rs1_i(alu_data_rs1),
        .data_rs2_i(alu_data_rs2),
        .alu_op_i(decode_to_exe_i.instr.alu_op),
        .data_rd_o(res_alu)
    );

    mul mul_inst(
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .stall_i(stall_i),
        .funct3_i(decode_to_exe_i.instr.instr.rtype.func3),
        .data_rs1_i(alu_data_rs1),
        .data_rs2_i(alu_data_rs2),
        .data_rd_o(res_mul)
    );

    logic taken_branch;

    branch branch_inst (
        .data_rs1_i(decode_to_exe_i.data_rs1),
        .data_rs2_i(decode_to_exe_i.data_rs2),
        .jump_kind_i(decode_to_exe_i.instr.jump_kind),
        .taken_o(taken_branch)
    );

    assign exe_to_mem_o.branch_taken = taken_branch & (exe_pipe_d[MAX_EXE_STAGES-1].instr.jump_kind != BNONE) & exe_pipe_d[MAX_EXE_STAGES-1].valid;
    instr_data_t result_instr;
    assign result_instr = exe_pipe_d[MAX_EXE_STAGES-1].instr;
    assign exe_to_mem_o.valid = exe_pipe_d[MAX_EXE_STAGES-1].valid;
    assign exe_to_mem_o.data_rs2 = exe_pipe_d[MAX_EXE_STAGES-1].data_rs2;
    logic indirect_jump;
    assign indirect_jump = result_instr.jump_kind == JUMP && result_instr.rs1_or_pc == RS1;
    assign exe_to_mem_o.result = result_instr.is_csr ? exe_pipe_d[MAX_EXE_STAGES-1].system_result :
                                 result_instr.is_mul ? res_mul :
                                 indirect_jump ? {res_alu[31:1], 1'b0} : res_alu;

    always_comb begin
        exe_to_mem_o.instr = result_instr;
        // A taken misaligned jump/branch traps at the source, before writing rd.
        if (exe_to_mem_o.branch_taken && exe_to_mem_o.result[1:0] != 2'b00) begin
            exe_to_mem_o.instr.xcpt = 1'b1;
            exe_to_mem_o.instr.xcpt_code = XCPT_INSTR_ADDR_MISALIGNED;
            exe_to_mem_o.instr.mtval = exe_to_mem_o.result;
        end
    end
endmodule
