`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_conv4_flow;
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,e1,e2,e3,out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic [7:0] f1[0:7],f2[0:15],f3[0:31],f4[0:63];
    logic ready,busy;
    logic [31:0] events[0:31]; logic [356:0] edges[0:31]; logic [511:0] expected[0:31];
    integer accepted=0,received=0,errors=0,checks=0;
    tiny_graph_conv4 #(.CONV1_WEIGHTS("../../../mem_tiny/conv_1_weights.mem"),.CONV2_WEIGHTS("../../../mem_tiny/conv_2_weights.mem"),.CONV3_WEIGHTS("../../../mem_tiny/conv_3_weights.mem"),.CONV4_WEIGHTS("../../../mem_tiny/conv_4_weights.mem")) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),
        .conv1_event(e1),.conv2_event(e2),.conv3_event(e3),.conv1_features(f1),.conv2_features(f2),.conv3_features(f3),
        .out_event(out_event),.out_edges(out_edges),.out_features(f4));
    always @(posedge clk) if(!reset && in_event.valid && ready) accepted<=accepted+1;
    always @(negedge clk) if(!reset && out_event.valid) begin
        checks++;
        if(received>=2) errors++;
        else begin
            if(out_event !== event_type'(events[received]) || out_edges !== edges[received]) errors++;
            for(int c=0;c<64;c++) begin checks++; if(f4[c] !== expected[received][8*c +: 8]) errors++; end
        end
        received++;
    end
    initial begin
        $readmemh("../../tiny_conv1_work/integrated_directed/events.mem",events);
        $readmemh("../../tiny_conv1_work/integrated_directed/edges.mem",edges);
        $readmemh("../integrated_directed/conv4.mem",expected);
        in_event='0; repeat(3) @(negedge clk); reset=0;
        while(!ready) @(negedge clk);
        in_event=event_type'(events[0]);
        @(negedge clk); in_event=event_type'(events[1]);
        checks++; if(ready || !busy) errors++;
        while(!ready) @(negedge clk);
        @(negedge clk); in_event='0;
        while(received<2) @(negedge clk);
        repeat(10) @(negedge clk);
        checks+=2; if(accepted!=2 || received!=2) errors++;
        $display("GRAPH_CONV4_FLOW accepted=%0d received=%0d checks=%0d errors=%0d",accepted,received,checks,errors);
        if(errors) $fatal(1,"FLOW FAIL"); $finish;
    end
    initial begin #1000000; $fatal(1,"watchdog"); end
endmodule
