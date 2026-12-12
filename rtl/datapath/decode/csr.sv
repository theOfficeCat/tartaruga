module csr
    import tartaruga_pkg::*;
    import riscv_pkg::*;
(
    input  logic       clk_i,
    input  logic       rstn_i,

    input  csr_addr_t  read_addr_i,
    input  logic       write_intent_i,
    output logic       illegal_o,
    output bus32_t     read_data_o,

    input  logic       write_i,
    input  csr_addr_t  write_addr_i,
    input  bus32_t     write_data_i,

    input  logic       trap_i,
    input  xcpt_code_t trap_code_i,
    input  bus32_t     trap_pc_i,
    input  bus32_t     trap_value_i,
    input  logic       mret_i,

    output bus32_t     trap_vector_o,
    output bus32_t     return_pc_o
);
    localparam csr_addr_t MSTATUS   = 12'h300;
    localparam csr_addr_t MISA      = 12'h301;
    localparam csr_addr_t MIE       = 12'h304;
    localparam csr_addr_t MTVEC     = 12'h305;
    localparam csr_addr_t MSTATUSH  = 12'h310;
    localparam csr_addr_t MSCRATCH  = 12'h340;
    localparam csr_addr_t MEPC      = 12'h341;
    localparam csr_addr_t MCAUSE    = 12'h342;
    localparam csr_addr_t MTVAL     = 12'h343;
    localparam csr_addr_t MIP       = 12'h344;
    localparam csr_addr_t MVENDORID = 12'hf11;
    localparam csr_addr_t MARCHID   = 12'hf12;
    localparam csr_addr_t MIMPID    = 12'hf13;
    localparam csr_addr_t MHARTID   = 12'hf14;
    localparam csr_addr_t MCONFIGPTR = 12'hf15;

    bus32_t mtvec_q, mscratch_q, mepc_q, mcause_q, mtval_q;
    logic mie_q, mpie_q;

    assign trap_vector_o = mtvec_q;
    assign return_pc_o = mepc_q;

    always_comb begin
        read_data_o = '0;
        illegal_o = write_intent_i && read_addr_i[11:10] == 2'b11;
        case (read_addr_i)
            // MPP is M: the core has no lower privilege modes.
            MSTATUS: read_data_o = 32'h00001800 | (bus32_t'(mpie_q) << 7) |
                                                 (bus32_t'(mie_q) << 3);
            MISA: read_data_o = 32'h40000100; // RV32, I; no full M extension.
            MTVEC: read_data_o = mtvec_q;
            MSCRATCH: read_data_o = mscratch_q;
            MEPC: read_data_o = mepc_q;
            MCAUSE: read_data_o = mcause_q;
            MTVAL: read_data_o = mtval_q;
            MIE, MIP, MSTATUSH, MVENDORID, MARCHID, MIMPID, MHARTID, MCONFIGPTR: ;
            default: illegal_o = 1'b1;
        endcase
    end

    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            mtvec_q <= '0;
            mscratch_q <= '0;
            mepc_q <= '0;
            mcause_q <= '0;
            mtval_q <= '0;
            mie_q <= 1'b0;
            mpie_q <= 1'b0;
        end else if (trap_i) begin
            mepc_q <= {trap_pc_i[31:2], 2'b00};
            mcause_q <= bus32_t'(trap_code_i);
            mtval_q <= trap_value_i;
            mpie_q <= mie_q;
            mie_q <= 1'b0;
        end else if (mret_i) begin
            mie_q <= mpie_q;
            mpie_q <= 1'b1;
        end else if (write_i) begin
            case (write_addr_i)
                MSTATUS: begin
                    mie_q <= write_data_i[3];
                    mpie_q <= write_data_i[7];
                end
                MTVEC: begin
                    // Only direct mode is implemented; retain on unsupported modes.
                    if (write_data_i[1:0] == 2'b00) begin
                        mtvec_q <= write_data_i;
                    end
                end
                MSCRATCH: mscratch_q <= write_data_i;
                MEPC: mepc_q <= {write_data_i[31:2], 2'b00};
                MCAUSE: mcause_q <= write_data_i;
                MTVAL: mtval_q <= write_data_i;
                default: ; // Legal hardwired CSRs ignore writes.
            endcase
        end
    end
endmodule
