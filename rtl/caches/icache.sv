module icache
    import tartaruga_pkg::*;
    import riscv_pkg::*;
(
    input  logic clk_i,
    input  logic rstn_i,
    input  bus32_t pc_i,
    input  logic fetch_valid_i,
    input  logic invalidate_i,

    output bus32_t mem_pc_o,
    output logic req_valid_o,
    input logic req_ready_i,
    input logic [511:0] mem_instr_line_i,
    input logic rsp_valid_i,
    output logic rsp_ready_o,
    input bus32_t rsp_mem_addr_i,

    output instruction_t instr_o,
    output logic valid_o
);

    localparam int NUM_SETS = 16;
    localparam int ASSOCIATIVITY = 2;
    localparam int INDEX_BITS = $clog2(NUM_SETS);
    localparam int WORDS_PER_LINE = 16;
    localparam int OFFSET_BITS = 2 + $clog2(WORDS_PER_LINE);
    localparam int TAG_BITS = 32 - INDEX_BITS - OFFSET_BITS;
    localparam int WAY_BITS = $clog2(ASSOCIATIVITY);
    localparam int WORD_SEL_BITS = $clog2(WORDS_PER_LINE);

    typedef struct {
        logic valid;
        logic [TAG_BITS-1:0] tag;
        instruction_t data[WORDS_PER_LINE];
    } cache_line_t;

    cache_line_t cache_mem[NUM_SETS][ASSOCIATIVITY];
    logic [WAY_BITS-1:0] lru_way[NUM_SETS];

    logic [INDEX_BITS-1:0] index;
    logic [TAG_BITS-1:0] tag_in;
    logic [WORD_SEL_BITS-1:0] word_offset;

    assign index = pc_i[OFFSET_BITS + INDEX_BITS - 1 : OFFSET_BITS];
    assign tag_in = pc_i[31 : OFFSET_BITS + INDEX_BITS];
    assign word_offset = pc_i[WORD_SEL_BITS+1:2];

    bus32_t line_aligned_addr;
    assign line_aligned_addr = {pc_i[31:OFFSET_BITS], {OFFSET_BITS{1'b0}}};

    logic hit;
    logic [ASSOCIATIVITY-1:0] hit_way;
    logic [WAY_BITS-1:0] hit_way_sel;

    always_comb begin
        hit = 1'b0;
        hit_way = '0;
        hit_way_sel = '0;

        for (int i = 0; i < ASSOCIATIVITY; i++) begin
            if (cache_mem[index][i].valid && (cache_mem[index][i].tag == tag_in)) begin
                hit = 1'b1;
                hit_way[i] = 1'b1;
                hit_way_sel = i[WAY_BITS-1:0];
            end
        end
    end

    assign instr_o = hit ? cache_mem[index][hit_way_sel].data[word_offset] : NOP_INSTR_HEX;
    assign valid_o = hit;

    logic pending_req; // track if a request is pending
    logic held_req;
    bus32_t held_addr;
    logic discard_fill;

    assign req_valid_o = !pending_req && (held_req || (!invalidate_i && fetch_valid_i && !hit));
    assign mem_pc_o = held_req ? held_addr : line_aligned_addr;
    assign rsp_ready_o = 1'b1; // always ready to accept response

    instruction_t received_line[WORDS_PER_LINE];

    always_comb begin
        for (int i = 0; i < WORDS_PER_LINE; i++) begin
            received_line[i] = mem_instr_line_i[(i*32)+:32];
        end
    end

    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            pending_req <= 1'b0;
            held_req <= 1'b0;
            held_addr <= '0;
            discard_fill <= 1'b0;

            for (int i = 0; i < NUM_SETS; i++) begin
                lru_way[i] <= '0;
                for (int j = 0; j < ASSOCIATIVITY; j++) begin
                    cache_mem[i][j].valid <= 1'b0;
                    cache_mem[i][j].tag <= '0;
                    for (int k = 0; k < WORDS_PER_LINE; k++) begin
                        cache_mem[i][j].data[k] <= '0;
                    end
                end
            end
        end else begin
            if (req_valid_o) begin
                held_req <= !req_ready_i;
                held_addr <= mem_pc_o;
            end

            if (rsp_valid_i) begin
                pending_req <= 1'b0;
            end else if (req_valid_o && req_ready_i) begin
                pending_req <= 1'b1;
            end

            if (rsp_valid_i) begin
                discard_fill <= 1'b0;
            end else if (invalidate_i && (pending_req || held_req)) begin
                // Drain a pre-fence request without installing its response.
                discard_fill <= 1'b1;
            end

            if (hit) begin
                // In a two-way set, the other way is now least recently used.
                lru_way[index] <= ~hit_way_sel;
            end

            if (invalidate_i) begin
                for (int i = 0; i < NUM_SETS; i++) begin
                    for (int j = 0; j < ASSOCIATIVITY; j++) begin
                        cache_mem[i][j].valid <= 1'b0;
                    end
                end
            end else if (rsp_valid_i && !discard_fill) begin
                logic [WAY_BITS-1:0] fill_way;
                logic [INDEX_BITS-1:0] rsp_index;
                logic [TAG_BITS-1:0] rsp_tag;

                rsp_index = rsp_mem_addr_i[OFFSET_BITS + INDEX_BITS - 1 : OFFSET_BITS];
                rsp_tag = rsp_mem_addr_i[31 : OFFSET_BITS + INDEX_BITS];

                // A concurrent hit in this set makes the other way the victim.
                fill_way = (hit && index == rsp_index) ? ~hit_way_sel : lru_way[rsp_index];

                cache_mem[rsp_index][fill_way].valid <= 1'b1;
                cache_mem[rsp_index][fill_way].tag <= rsp_tag;

                for (int k = 0; k < WORDS_PER_LINE; k++) begin
                    cache_mem[rsp_index][fill_way].data[k] <= received_line[k];
                end

                lru_way[rsp_index] <= ~fill_way;
            end
        end
    end

endmodule
