`timescale 1ns/1ps
module tb_context_memory_bram_param #(
    parameter int DATA_WIDTH = 64
);
    localparam int DEPTH = 700;
    localparam int AW = $clog2(DEPTH);
    logic clk=0, reset=1, clear_valid=0, write_enable=0, read_enable=0;
    logic [AW-1:0] write_address=0, read_address=0;
    logic [DATA_WIDTH-1:0] write_data='0, read_data;
    logic address_valid, read_valid;
    integer checks=0, errors=0;
    always #5 clk=~clk;
    tiny_context_memory_bram_param #(.DEPTH(DEPTH),.DATA_WIDTH(DATA_WIDTH),.ADDR_WIDTH(AW)) dut(.*);

    function automatic [DATA_WIDTH-1:0] pattern(input integer seed);
        logic [DATA_WIDTH-1:0] v;
        for (int b=0;b<DATA_WIDTH/8;b++) v[b*8 +: 8] = 8'((seed+37*b) ^ (seed >> (b%5)));
        return v;
    endfunction

    task automatic write_word(input integer addr, input logic [DATA_WIDTH-1:0] value);
        @(negedge clk); write_enable=1; write_address=AW'(addr); write_data=value;
        @(negedge clk); write_enable=0;
    endtask
    task automatic read_word(input integer addr, input logic [DATA_WIDTH-1:0] expected, input bit valid_expected);
        @(negedge clk); read_enable=1; read_address=AW'(addr);
        @(posedge clk); #1;
        checks++;
        if (read_data !== expected || read_valid !== valid_expected) begin
            errors++; $display("MEM_READ width=%0d addr=%0d expected_valid=%b got_valid=%b",DATA_WIDTH,addr,valid_expected,read_valid);
        end
        @(negedge clk); read_enable=0;
    endtask

    initial begin
        repeat(2) @(negedge clk); reset=0;
        checks++; if(address_valid) begin errors++; $display("MEM_RESET_VALID width=%0d",DATA_WIDTH); end
        write_word(0,pattern(11));
        write_word(699,pattern(91));
        checks++; if(!address_valid) begin errors++; $display("MEM_VALID_LOOKUP width=%0d",DATA_WIDTH); end
        read_word(0,pattern(11),1);
        read_word(699,pattern(91),1);

        // Registered read-first collision: the old payload is returned while
        // the same edge writes a new full-width word to the same address.
        @(negedge clk); read_enable=1; read_address=0; write_enable=1; write_address=0; write_data=pattern(222);
        @(posedge clk); #1; checks++;
        if(read_data!==pattern(11) || !read_valid) begin errors++; $display("MEM_READ_FIRST width=%0d",DATA_WIDTH); end
        @(negedge clk); read_enable=0; write_enable=0;
        read_word(0,pattern(222),1);

        @(negedge clk); clear_valid=1;
        @(negedge clk); clear_valid=0;
        checks++; if(address_valid) begin errors++; $display("MEM_CLEAR_VALID width=%0d",DATA_WIDTH); end
        read_word(699,pattern(91),0); // payload persists, validity rejects it.

        write_word(699,pattern(91));
        @(negedge clk); reset=1;
        @(negedge clk); reset=0;
        checks++; if(address_valid) begin errors++; $display("MEM_RESET_CLEAR width=%0d",DATA_WIDTH); end
        read_word(699,pattern(91),0);
        // Keep the test alive past Vivado's default initial run 1000 ns so
        // the GUI's subsequent `run all` completes this test only once.
        #2000;
        $display("CONTEXT_MEMORY width=%0d depth=%0d checks=%0d errors=%0d",DATA_WIDTH,DEPTH,checks,errors);
        if(errors) $fatal(1,"context memory failure");
        $finish;
    end
    initial begin #100000; $fatal(1,"context memory watchdog"); end
endmodule
