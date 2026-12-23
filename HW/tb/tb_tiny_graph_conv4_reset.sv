`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_conv4_reset;
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,e1,e2,e3,out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic [7:0] f1[0:7],f2[0:15],f3[0:31],f4[0:63];
    logic ready,busy;
    logic [31:0] events[0:31]; logic [356:0] edges[0:31]; logic [511:0] expected[0:31];
    integer checks=0,errors=0;
    tiny_graph_conv4 #(.CONV1_WEIGHTS("../../../mem_tiny/conv_1_weights.mem"),.CONV2_WEIGHTS("../../../mem_tiny/conv_2_weights.mem"),.CONV3_WEIGHTS("../../../mem_tiny/conv_3_weights.mem"),.CONV4_WEIGHTS("../../../mem_tiny/conv_4_weights.mem")) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),
        .conv1_event(e1),.conv2_event(e2),.conv3_event(e3),.conv1_features(f1),.conv2_features(f2),.conv3_features(f3),
        .out_event(out_event),.out_edges(out_edges),.out_features(f4));
    task automatic send;
        while(!ready) @(negedge clk);
        in_event=event_type'(events[0]); @(negedge clk); in_event='0;
    endtask
    task automatic first;
        send(); while(!out_event.valid) @(negedge clk);
        checks++; if(out_event !== event_type'(events[0]) || out_edges !== edges[0]) errors++;
        for(int c=0;c<64;c++) begin checks++; if(f4[c] !== expected[0][8*c +: 8]) errors++; end
        @(negedge clk);
    endtask
    function automatic logic stage_busy(input integer stage);
        case(stage)
            0: stage_busy=dut.first3.first2.graph_conv1.graph_busy;
            1: stage_busy=dut.first3.first2.graph_conv1.conv_busy;
            2: stage_busy=dut.first3.first2.conv2.busy;
            3: stage_busy=dut.first3.conv3.busy;
            4: stage_busy=dut.conv4.busy;
            default: stage_busy=0;
        endcase
    endfunction
    initial begin
        $readmemh("../../tiny_conv1_work/integrated_directed/events.mem",events);
        $readmemh("../../tiny_conv1_work/integrated_directed/edges.mem",edges);
        $readmemh("../integrated_directed/conv4.mem",expected);
        in_event='0; repeat(3) @(negedge clk); reset=0;
        for(int stage=0;stage<5;stage++) begin
            first(); send();
            while(!stage_busy(stage)) @(negedge clk);
            checks++; if(ready || !busy) errors++;
            reset=1; @(negedge clk); reset=0;
            repeat(3000) begin @(negedge clk); checks++; if(out_event.valid) errors++; end
            checks++; if(!ready || busy) errors++;
            first(); reset=1; @(negedge clk); reset=0; @(negedge clk);
        end
        $display("GRAPH_CONV4_RESET checks=%0d errors=%0d",checks,errors);
        if(errors) $fatal(1,"RESET FAIL"); $finish;
    end
    initial begin #1000000; $fatal(1,"watchdog"); end
endmodule
