module decoder
    import tartaruga_pkg::*;
    import riscv_pkg::*;
(
    input bus32_t pc_i,
    input instruction_t instr_i,
    input rob_idx_t rob_idx_i,
    input int id_decode_i,

    input logic csr_illegal_i,

    input logic xcpt_i,
    input xcpt_code_t xcpt_code_i,
    output instr_data_t instr_decoded_o
);

    //assign instr_decoded_o = '0;
    logic illegal_instr;

    always_comb begin
        instr_decoded_o.pc = pc_i;
        instr_decoded_o.instr = instr_i;
        //instr_decoded_o.addr_rs1 = (instr_decoded_o.rs1_or_pc == RS1) ? instr_i.rtype.rs1 : '0;
        //instr_decoded_o.addr_rs2 = (instr_decoded_o.rs2_or_imm == RS2) ? instr_i.rtype.rs2 : '0;
        instr_decoded_o.addr_rs1 = instr_i.rtype.rs1;
        instr_decoded_o.addr_rs2 = instr_i.rtype.rs2;
        instr_decoded_o.addr_rd = instr_i.rtype.rd;
        instr_decoded_o.exe_stages = 3'b1;
        instr_decoded_o.is_mul = 1'b0;
        instr_decoded_o.rob_idx = rob_idx_i;
        instr_decoded_o.kanata_id = id_decode_i;
        instr_decoded_o.xcpt = xcpt_i;
        instr_decoded_o.xcpt_code = xcpt_code_i;
        instr_decoded_o.mtval = pc_i;
        instr_decoded_o.is_csr = 1'b0;
        instr_decoded_o.mret = 1'b0;
        instr_decoded_o.is_fence = 1'b0;
        instr_decoded_o.is_fence_i = 1'b0;

        instr_decoded_o.write_enable = 1'b0;
        instr_decoded_o.rs1_or_pc = RS1;
        instr_decoded_o.rs2_or_imm = RS2;
        instr_decoded_o.alu_op = ADD;
        instr_decoded_o.wb_origin = ALU;
        instr_decoded_o.store_to_mem = 1'b0;
        instr_decoded_o.mem_size = MEM_WORD;
        instr_decoded_o.load_unsigned = 1'b0;
        instr_decoded_o.jump_kind = BNONE;

        illegal_instr = 1'b0;

        casez ({instr_i.rtype.opcode, instr_i.rtype.func3})
            {OP_ALU_I, 3'b???}: begin
                instr_decoded_o.write_enable = 1'b1;
                instr_decoded_o.rs1_or_pc = RS1;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.wb_origin = ALU;
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = BNONE;

                case (instr_i.rtype.func3)
                    F3_ADD_SUB: begin //ADDI
                        instr_decoded_o.alu_op = ADD;
                    end
                    F3_SLT: begin //SLTI
                        instr_decoded_o.alu_op = SLT;
                    end
                    F3_SLTU: begin //SLTIU
                        instr_decoded_o.alu_op = SLTU;
                    end
                    F3_XOR: begin //XORI
                        instr_decoded_o.alu_op = XOR;
                    end
                    F3_OR: begin //ORI
                        instr_decoded_o.alu_op = OR;
                    end
                    F3_AND: begin //ANDI
                        instr_decoded_o.alu_op = AND;
                    end
                    F3_SLL: begin //SLLI
                        case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = SLL;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_SRL_SRA: begin //SRLI and SRAI
                        case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = SRL;
                            end
                            F7_ALU_MODIFIED: begin
                                instr_decoded_o.alu_op = SRA;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    default: begin
                        illegal_instr = 1'b1;
                    end
                endcase
            end

            {OP_ALU, 3'b???}: begin
                instr_decoded_o.write_enable = 1'b1;
                instr_decoded_o.rs1_or_pc = RS1;
                instr_decoded_o.rs2_or_imm = RS2;
                instr_decoded_o.wb_origin = ALU;
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = BNONE;

                if (instr_i.rtype.func7 == F7_MUL) begin
                    case (instr_i.rtype.func3)
                        F3_MUL, F3_MULH, F3_MULHSU, F3_MULHU: begin
                            instr_decoded_o.is_mul = 1'b1;
                            instr_decoded_o.exe_stages = EXE_STAGES_MULT;
                        end
                        default: illegal_instr = 1'b1;
                    endcase
                end else case (instr_i.rtype.func3)
                    F3_ADD_SUB: begin
                        case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = ADD;
                            end
                            F7_ALU_MODIFIED: begin
                                instr_decoded_o.alu_op = SUB;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_SLL: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = SLL;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_SLT: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = SLT;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_SLTU: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = SLTU;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_XOR: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = XOR;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_SRL_SRA: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = SRL;
                            end
                            F7_ALU_MODIFIED: begin
                                instr_decoded_o.alu_op = SRA;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_OR: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = OR;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end
                    F3_AND: begin
                         case (instr_i.rtype.func7)
                            F7_ALU_NORMAL: begin
                                instr_decoded_o.alu_op = AND;
                            end
                            default: begin
                                illegal_instr = 1'b1;
                            end
                        endcase
                    end

                    default: begin
                        illegal_instr = 1'b1;
                    end
                endcase
            end

            {OP_LUI, 3'b???}: begin
                instr_decoded_o.write_enable = 1'b1;
                instr_decoded_o.rs1_or_pc = RS1;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.alu_op = ADD;
                instr_decoded_o.wb_origin = ALU;
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = BNONE;

                instr_decoded_o.addr_rs1 = '0; // Hardcoded to x0 which is hardwired to 0
            end

            {OP_AUIPC, 3'b???}: begin
                instr_decoded_o.write_enable = 1'b1;
                instr_decoded_o.rs1_or_pc = PC;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.alu_op = ADD;
                instr_decoded_o.wb_origin = ALU;
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = BNONE;
            end

            {OP_LW, F3_BYTE}, {OP_LW, F3_HALF}, {OP_LW, F3_WORD},
            {OP_LW, F3_BYTE_U}, {OP_LW, F3_HALF_U},
            {OP_SW, F3_BYTE}, {OP_SW, F3_HALF}, {OP_SW, F3_WORD}: begin
                instr_decoded_o.store_to_mem = instr_i.rtype.opcode == OP_SW;
                instr_decoded_o.write_enable = !instr_decoded_o.store_to_mem;
                instr_decoded_o.rs1_or_pc = RS1;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.alu_op = ADD;
                instr_decoded_o.wb_origin = instr_decoded_o.store_to_mem ? ALU : MEM;
                instr_decoded_o.jump_kind = BNONE;
                case (instr_i.itype.func3)
                    F3_BYTE, F3_BYTE_U: instr_decoded_o.mem_size = MEM_BYTE;
                    F3_HALF, F3_HALF_U: instr_decoded_o.mem_size = MEM_HALF;
                    default: instr_decoded_o.mem_size = MEM_WORD;
                endcase
                instr_decoded_o.load_unsigned = instr_i.itype.func3 == F3_BYTE_U ||
                                                instr_i.itype.func3 == F3_HALF_U;
            end
            {OP_BRANCH, 3'b???}: begin
                instr_decoded_o.write_enable = 1'b0;
                instr_decoded_o.rs1_or_pc = PC;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.alu_op = ADD;
                instr_decoded_o.wb_origin = ALU; // Not really needed because not write enable on regfile
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = BNONE;

                case (instr_i.btype.func3)
                    F3_BEQ: begin
                        instr_decoded_o.jump_kind = BEQ;
                    end
                    F3_BNE: begin
                        instr_decoded_o.jump_kind = BNE;
                    end
                    F3_BLT: begin
                        instr_decoded_o.jump_kind = BLT;
                    end
                    F3_BLTU: begin
                        instr_decoded_o.jump_kind = BLTU;
                    end
                    F3_BGE: begin
                        instr_decoded_o.jump_kind = BGE;
                    end
                    F3_BGEU: begin
                        instr_decoded_o.jump_kind = BGEU;
                    end
                    default: begin
                        illegal_instr = 1'b1;
                    end
                endcase
            end
            {OP_JAL, 3'b???}: begin
                instr_decoded_o.write_enable = 1'b1;
                instr_decoded_o.rs1_or_pc = PC;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.alu_op = ADD;
                instr_decoded_o.wb_origin = PC_4;
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = JUMP;
            end
            {OP_JALR, F3_JALR}: begin
                instr_decoded_o.write_enable = 1'b1;
                instr_decoded_o.rs1_or_pc = RS1;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.alu_op = ADD;
                instr_decoded_o.wb_origin = PC_4;
                instr_decoded_o.store_to_mem = 1'b0;
                instr_decoded_o.jump_kind = JUMP;
            end
            {OP_MISC_MEM, F3_FENCE}, {OP_MISC_MEM, F3_FENCE_I}: begin
                instr_decoded_o.addr_rs1 = '0;
                instr_decoded_o.addr_rs2 = '0;
                instr_decoded_o.is_fence = 1'b1;
                instr_decoded_o.is_fence_i = instr_i.itype.func3 == F3_FENCE_I;
            end
            {OP_SYSTEM, F3_CSRRW}, {OP_SYSTEM, F3_CSRRS}, {OP_SYSTEM, F3_CSRRC},
            {OP_SYSTEM, F3_CSRRWI}, {OP_SYSTEM, F3_CSRRSI}, {OP_SYSTEM, F3_CSRRCI}: begin
                instr_decoded_o.is_csr = 1'b1;
                instr_decoded_o.rs2_or_imm = IMM;
                instr_decoded_o.write_enable = 1'b1;
                if (instr_i.itype.func3 >= F3_CSRRWI) begin
                    instr_decoded_o.addr_rs1 = '0;
                end
                illegal_instr = csr_illegal_i;
            end
            {OP_SYSTEM, 3'b000}: begin
                instr_decoded_o.addr_rs1 = '0;
                instr_decoded_o.addr_rs2 = '0;
                case (instr_i.instruction)
                    INSTR_ECALL: begin
                        instr_decoded_o.xcpt = 1'b1;
                        instr_decoded_o.xcpt_code = XCPT_ECALL_M;
                        instr_decoded_o.mtval = '0;
                    end
                    INSTR_EBREAK: begin
                        instr_decoded_o.xcpt = 1'b1;
                        instr_decoded_o.xcpt_code = XCPT_BREAKPOINT;
                    end
                    INSTR_MRET: begin
                        instr_decoded_o.is_csr = 1'b1;
                        instr_decoded_o.mret = 1'b1;
                        instr_decoded_o.jump_kind = JUMP;
                    end
                    INSTR_WFI: ; // Legal to resume immediately.
                    default: illegal_instr = 1'b1;
                endcase
            end
            default: begin
                illegal_instr = 1'b1;
            end
        endcase

        if (illegal_instr) begin
            instr_decoded_o.xcpt = 1'b1;
            instr_decoded_o.xcpt_code = XCPT_ILLEGAL_INSTR;
            instr_decoded_o.mtval = instr_i.instruction;
        end
        if (xcpt_i) begin
            instr_decoded_o.xcpt = 1'b1;
            instr_decoded_o.xcpt_code = xcpt_code_i;
            instr_decoded_o.mtval = pc_i;
        end
        if (instr_decoded_o.xcpt) begin
            instr_decoded_o.addr_rs1 = '0;
            instr_decoded_o.addr_rs2 = '0;
            instr_decoded_o.write_enable = 1'b0;
            instr_decoded_o.store_to_mem = 1'b0;
            instr_decoded_o.wb_origin = ALU;
            instr_decoded_o.is_csr = 1'b0;
            instr_decoded_o.mret = 1'b0;
            instr_decoded_o.is_fence = 1'b0;
            instr_decoded_o.is_fence_i = 1'b0;
            instr_decoded_o.is_mul = 1'b0;
            instr_decoded_o.exe_stages = 3'b1;
            instr_decoded_o.jump_kind = BNONE;
        end

        // hardwire source registers to x0 if there is no reading from there
        // to avoid problems with hazard detection
        if ((instr_decoded_o.rs1_or_pc == PC && instr_decoded_o.jump_kind == BNONE) || instr_i.rtype.opcode == OP_JAL) begin
            instr_decoded_o.addr_rs1 = '0;
        end

        if (instr_decoded_o.rs2_or_imm == IMM &&
            !instr_decoded_o.store_to_mem &&
            (instr_decoded_o.jump_kind == BNONE || instr_decoded_o.jump_kind == JUMP)) begin
            instr_decoded_o.addr_rs2 = '0;
        end
    end

endmodule
