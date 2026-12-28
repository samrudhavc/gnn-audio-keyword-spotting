`timescale 1ns/1ps

module tb_tiny_context_memory_bram;
    localparam int DEPTH = 700;
    logic clk = 1'b0;
    logic reset = 1'b1;
    logic clear_valid = 1'b0;
    logic write_enable = 1'b0;
    logic [9:0] write_address = '0;
    logic [63:0] write_data = '0;
    logic read_enable = 1'b0;
    logic [9:0] read_address = '0;
    logic [63:0] read_data;
    logic read_valid;
    logic test_done = 1'b0;
    integer checks = 0;

    always #5 clk = ~clk;

    tiny_context_memory_bram #(.DEPTH(DEPTH), .DATA_WIDTH(64), .ADDR_WIDTH(10)) dut (.*);

    task automatic write_word(input integer addr, input logic [63:0] data);
        @(negedge clk);
        write_enable = 1'b1;
        write_address = addr[9:0];
        write_data = data;
        @(posedge clk);
        #1;
        @(negedge clk);
        write_enable = 1'b0;
    endtask

    task automatic read_word(input integer addr, input logic [63:0] expected_data,
                             input logic expected_valid, input logic compare_data);
        logic [63:0] old_data;
        old_data = read_data;
        @(negedge clk);
        read_enable = 1'b1;
        read_address = addr[9:0];
        #1;
        if (read_data !== old_data) $fatal(1, "read was not registered before clock edge");
        @(posedge clk);
        #1;
        if (read_valid !== expected_valid)
            $fatal(1, "valid mismatch at address %0d got %b expected %b", addr, read_valid, expected_valid);
        checks++;
        if (compare_data) begin
            if (read_data !== expected_data)
                $fatal(1, "data mismatch at address %0d got %h expected %h", addr, read_data, expected_data);
            checks++;
        end
        @(negedge clk);
        read_enable = 1'b0;
    endtask

    initial begin
        repeat (2) @(posedge clk);
        #1;
        if (read_valid !== 1'b0) $fatal(1, "reset did not clear read_valid");
        checks++;
        @(negedge clk);
        reset = 1'b0;

        // Invalid entries are distinguishable without initializing payload RAM.
        read_word(5, '0, 1'b0, 1'b0);

        // First and last legal addresses plus independent feature vectors.
        write_word(0, 64'h01020304_05060708);
        write_word(699, 64'h8899aabb_ccddeeff);
        read_word(0, 64'h01020304_05060708, 1'b1, 1'b1);
        read_word(699, 64'h8899aabb_ccddeeff, 1'b1, 1'b1);

        // The boundary clear invalidates all entries without clearing payload.
        @(negedge clk);
        clear_valid = 1'b1;
        @(posedge clk);
        #1;
        checks++;
        @(negedge clk);
        clear_valid = 1'b0;
        read_word(0, 64'h01020304_05060708, 1'b0, 1'b1);
        read_word(699, 64'h8899aabb_ccddeeff, 1'b0, 1'b1);

        // Reset invalidates context; a subsequent write restores one address.
        @(negedge clk);
        reset = 1'b1;
        @(posedge clk);
        #1;
        if (read_valid !== 1'b0) $fatal(1, "reset did not clear valid output");
        checks++;
        @(negedge clk);
        reset = 1'b0;
        write_word(17, 64'hdeadbeef_12345678);
        read_word(17, 64'hdeadbeef_12345678, 1'b1, 1'b1);

        // Same-address read/write is explicitly read-first: old word/valid
        // appears on the collision edge; the replacement is visible next read.
        @(negedge clk);
        read_enable = 1'b1;
        read_address = 10'd17;
        write_enable = 1'b1;
        write_address = 10'd17;
        write_data = 64'h01234567_89abcdef;
        @(posedge clk);
        #1;
        if (read_valid !== 1'b1 || read_data !== 64'hdeadbeef_12345678)
            $fatal(1, "same-address collision did not return old data/valid");
        checks += 2;
        @(negedge clk);
        read_enable = 1'b0;
        write_enable = 1'b0;
        read_word(17, 64'h01234567_89abcdef, 1'b1, 1'b1);

        test_done = 1'b1;
        $display("CONTEXT_MEMORY checks=%0d errors=0 depth=%0d width=64 read_latency=1 read_during_write=read_first", checks, DEPTH);
        $finish;
    end

    initial begin
        #100000;
        if (!test_done) $fatal(1, "context memory testbench watchdog timeout");
    end
endmodule
