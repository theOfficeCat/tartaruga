function int read_mem(input int addr);
    return addr + 32'h1000;
endfunction

module tb_imem_wrapper;
    import tartaruga_pkg::*;

    logic clk_i;
    logic rstn_i;

    logic       req_valid_i;
    logic       req_ready_o;
    bus32_t     pc_i;

    logic       rsp_valid_o;
    logic       rsp_ready_i;
    bus32_t     rsp_mem_addr_o;
    logic [511:0] instr_line_o;
    int responses = 0;

    imem_wrapper dut (
        .clk_i        (clk_i),
        .rstn_i       (rstn_i),
        .req_valid_i  (req_valid_i),
        .req_ready_o  (req_ready_o),
        .pc_i         (pc_i),
        .rsp_valid_o  (rsp_valid_o),
        .rsp_ready_i  (rsp_ready_i),
        .rsp_mem_addr_o(rsp_mem_addr_o),
        .instr_line_o (instr_line_o)
    );

    initial clk_i = 0;
    always #5 clk_i = ~clk_i;

    initial begin
        $dumpfile("wave.fst");
        $dumpvars(0, tb_imem_wrapper);

        rstn_i = 0;
        req_valid_i = 0;
        pc_i = '0;
        rsp_ready_i = 1;
        #20;
        rstn_i = 1;

        repeat (2) @(posedge clk_i);

        send_request(32'h0000_0000);
        repeat (2) @(posedge clk_i);
        send_request(32'h0000_0040);
        repeat (2) @(posedge clk_i);
        send_request(32'h0000_0080);
        repeat (2) @(posedge clk_i);
        send_request(32'h0000_00C0);
        repeat (2) @(posedge clk_i);

        repeat (15) @(posedge clk_i);

        if (responses != 4) $fatal(1, "expected four instruction lines, got %0d", responses);
        $finish;
    end

    task send_request(input bus32_t pc);
        begin
            $display("[%0t] Start of sending request", $time);
            @(negedge clk_i);
            pc_i = pc;
            req_valid_i = 1'b1;

            do @(posedge clk_i); while (!req_ready_o);
            @(negedge clk_i);
            req_valid_i = 1'b0;
            $display("[%0t] End of sending request", $time);
        end
    endtask

    always @(posedge clk_i) begin
        if (rsp_valid_o && rsp_ready_i) begin
            if (rsp_mem_addr_o != responses * 64) $fatal(1, "unexpected response address");
            for (int word = 0; word < 16; ++word) begin
                if (instr_line_o[word*32 +: 32] != read_mem(rsp_mem_addr_o + word*4))
                    $fatal(1, "unexpected instruction at word %0d", word);
            end
            responses++;
            $display("[%0t] RESP: ADDR=%h", $time, rsp_mem_addr_o);
        end
    end

endmodule
