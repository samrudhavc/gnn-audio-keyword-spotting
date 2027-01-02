`timescale 1ns/1ps
module tb_tiny_bounded_divider_pipelined;
    localparam int SUM_W=22, COUNT_W=15, TAG_W=6, DEPTH=2048;
    logic clk=0, reset=1, in_valid=0;
    logic [SUM_W-1:0] in_numerator=0;
    logic [COUNT_W-1:0] in_denominator=0;
    logic [TAG_W-1:0] in_channel=0;
    logic out_valid;
    logic [7:0] out_quotient;
    logic [COUNT_W-1:0] out_remainder, out_denominator;
    logic [TAG_W-1:0] out_channel;
    logic expected_valid [0:DEPTH-1];
    integer expected_q [0:DEPTH-1], expected_r [0:DEPTH-1];
    integer expected_den [0:DEPTH-1], expected_channel [0:DEPTH-1];
    integer cycle=0, accepted=0, retired=0, aborted=0, checks=0, errors=0;
    integer last_issue=-1, ii_min=32'h7fffffff, latency_min=32'h7fffffff, latency_max=0;
    integer ii_samples=0;
    always #5 clk=~clk;

    tiny_bounded_divider_pipelined #(
        .SUM_WIDTH(SUM_W), .COUNT_WIDTH(COUNT_W), .CHANNELS(64), .CHANNEL_WIDTH(TAG_W)
    ) dut (
        .clk, .reset, .in_valid, .in_numerator, .in_denominator, .in_channel,
        .out_valid, .out_quotient, .out_remainder, .out_denominator, .out_channel
    );

    always @(posedge clk) begin : scoreboard
        integer now_cycle, due, pending;
        now_cycle=cycle;
        if (reset) begin
            pending=0;
            for (int k=0;k<DEPTH;k++) begin
                if (expected_valid[k]) pending++;
                expected_valid[k]=0;
            end
            aborted=aborted+pending;
        end else if (in_valid) begin
            due=now_cycle+8;
            if (due>=DEPTH || expected_valid[due]) begin
                errors++;
                $display("DIVIDER scoreboard schedule collision cycle=%0d due=%0d",now_cycle,due);
            end else begin
                expected_q[due]=in_numerator / in_denominator;
                expected_r[due]=in_numerator % in_denominator;
                expected_den[due]=in_denominator;
                expected_channel[due]=in_channel;
                expected_valid[due]=1;
                accepted++;
                if (last_issue>=0) begin
                    if (now_cycle-last_issue<ii_min) ii_min=now_cycle-last_issue;
                    ii_samples++;
                end
                last_issue=now_cycle;
            end
        end
        #1;
        if (!reset && expected_valid[now_cycle]) begin
            checks+=4;
            if (!out_valid) begin errors++; $display("DIVIDER missing token at cycle=%0d",now_cycle); end
            else begin
                if (out_quotient !== expected_q[now_cycle][7:0]) begin errors++; $display("DIVIDER quotient cycle=%0d expected=%0d got=%0d",now_cycle,expected_q[now_cycle],out_quotient); end
                if (out_remainder !== expected_r[now_cycle][COUNT_W-1:0]) begin errors++; $display("DIVIDER remainder cycle=%0d expected=%0d got=%0d",now_cycle,expected_r[now_cycle],out_remainder); end
                if (out_denominator !== expected_den[now_cycle][COUNT_W-1:0]) begin errors++; $display("DIVIDER denominator tag mismatch cycle=%0d",now_cycle); end
                if (out_channel !== expected_channel[now_cycle][TAG_W-1:0]) begin errors++; $display("DIVIDER channel tag mismatch cycle=%0d expected=%0d got=%0d",now_cycle,expected_channel[now_cycle],out_channel); end
                retired++;
                if (now_cycle-(now_cycle-8)<latency_min) latency_min=8;
                if (8>latency_max) latency_max=8;
            end
            expected_valid[now_cycle]=0;
        end else if (!reset && out_valid) begin
            errors++; checks++;
            $display("DIVIDER unexpected token cycle=%0d",now_cycle);
        end
        cycle=now_cycle+1;
    end

    task automatic step(input bit valid, input logic [SUM_W-1:0] numerator,
                        input logic [COUNT_W-1:0] denominator, input logic [TAG_W-1:0] channel);
        @(negedge clk);
        in_valid=valid; in_numerator=numerator; in_denominator=denominator; in_channel=channel;
        @(posedge clk); #2;
    endtask

    task automatic send(input integer numerator, input integer denominator, input integer channel);
        if (numerator<0 || numerator>4177920 || denominator<1 || denominator>16384 ||
            numerator>255*denominator || channel<0 || channel>63) $fatal(1,"bad directed token");
        step(1'b1,numerator[SUM_W-1:0],denominator[COUNT_W-1:0],channel[TAG_W-1:0]);
    endtask

    initial begin : stimulus
        integer denominator, numerator;
        for(int i=0;i<DEPTH;i++) expected_valid[i]=0;
        repeat(3) @(negedge clk); reset=0;

        send(0,1,0); send(255,1,1); send(0,16384,2); send(4177920,16384,63);
        send(5,2,3); send(7,2,4); send(4,2,5); send(6,3,6);
        send(6,5,7); send(8,5,8);
        // Consecutive valid tokens, preserving channel tags and II=1.
        for(int i=0;i<64;i++) send((i*337)%((1+i%31)*255+1),1+i%31,i);
        // Bubbles do not disturb token order or latency.
        for(int i=0;i<12;i++) begin
            step(0,0,1,0);
            send((i*7919)%((17+i)*255+1),17+i,(63-i));
        end
        // Deterministic representative values over the complete denominator range.
        for(int i=0;i<128;i++) begin
            denominator=1+((i*7919+17)%16384);
            numerator=(i*104729+12345)%(255*denominator+1);
            send(numerator,denominator,i%64);
        end

        // Reset with a number of quotient tokens still in flight.
        for(int i=0;i<5;i++) send((i+1)*7,11+i,i);
        step(0,0,1,0); step(0,0,1,0);
        @(negedge clk); reset=1; in_valid=0;
        @(posedge clk); #2;
        @(negedge clk); reset=0;
        for(int i=0;i<9;i++) step(0,0,1,0);
        for(int i=0;i<16;i++) send((i*97)%((101+i)*255+1),101+i,(i*3)%64);
        for(int i=0;i<12;i++) step(0,0,1,0);

        checks+=3;
        if (accepted != retired+aborted) begin errors++; $display("DIVIDER accounting accepted=%0d retired=%0d aborted=%0d",accepted,retired,aborted); end
        if (ii_min != 1 || ii_samples < 63) begin errors++; $display("DIVIDER II expected 1 got %0d samples=%0d",ii_min,ii_samples); end
        if (latency_min != 8 || latency_max != 8) begin errors++; $display("DIVIDER latency expected 8 got min=%0d max=%0d",latency_min,latency_max); end
        $display("BOUNDED_DIVIDER accepted=%0d retired=%0d reset_aborted=%0d latency_min=%0d latency_max=%0d issue_ii_min=%0d checks=%0d errors=%0d",accepted,retired,aborted,latency_min,latency_max,ii_min,checks,errors);
        if(errors) $fatal(1,"BOUNDED_DIVIDER FAIL");
        $finish;
    end
    initial begin #2000000; $fatal(1,"BOUNDED_DIVIDER watchdog"); end
endmodule
