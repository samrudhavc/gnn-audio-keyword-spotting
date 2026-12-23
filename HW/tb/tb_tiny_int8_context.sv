`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_int8_context;
    parameter int LAYER=2;
    parameter string WEIGHTS_PATH="../../../mem_tiny/conv_2_weights.mem";
    localparam int IN_CH=LAYER==2 ? 8 : LAYER==3 ? 16 : 32;
    localparam int OUT_CH=IN_CH*2;
    localparam int ZI=LAYER==2 ? 123 : LAYER==3 ? 147 : 135;
    localparam int ZW=LAYER==2 ? 131 : LAYER==3 ? 114 : 119;
    localparam int ZO=LAYER==2 ? 147 : LAYER==3 ? 135 : 118;
    localparam longint SCALE=LAYER==2 ? 261778656 : LAYER==3 ? 302987200 : 263328320;
    localparam longint MULT=LAYER==2 ? 62865412 : LAYER==3 ? 45890364 : 48936452;
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,out_event;
    edge_type [MAX_EDGES-1:0] in_edges,out_edges;
    logic [7:0] inputs[0:IN_CH-1],outputs[0:OUT_CH-1];
    logic ready,busy;
    logic [IN_CH*8-1:0] input_mem[0:28];
    logic [OUT_CH*8-1:0] expected[0:28];
    integer checks=0,errors=0;
    convolution_tiny_int8 #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(inputs),.ready(ready),.busy(busy),.out_event(out_event),.out_edges(out_edges),.out_features(outputs));
    task automatic send(input logic last,input logic fake_edge,input integer channel);
        while(!ready) @(negedge clk);
        in_event='0; in_event.valid=1; in_event.is_last=last; in_event.f=channel; in_event.t=1000;
        in_edges='0; if(fake_edge) begin in_edges[0].is_connected=1; in_edges[0].dt=10; end
        @(negedge clk); in_event='0;
    endtask
    initial begin
        if(LAYER==2) begin $readmemh("../../tiny_conv1_work/directed/integer.mem",input_mem); $readmemh("../directed/conv2.mem",expected); end
        else if(LAYER==3) begin $readmemh("../directed/conv2.mem",input_mem); $readmemh("../directed/conv3.mem",expected); end
        else begin $readmemh("../directed/conv3.mem",input_mem); $readmemh("../directed/conv4.mem",expected); end
        in_event='0; in_edges='0;
        for(int c=0;c<IN_CH;c++) inputs[c]=input_mem[0][8*c +: 8];
        repeat(3) @(negedge clk); reset=0;
        send(0,0,200); while(!out_event.valid) @(negedge clk); @(negedge clk);
        checks++; if(!dut.context_valid[200]) errors++;
        send(1,0,201); while(!out_event.valid) @(negedge clk); @(negedge clk);
        checks++; if(dut.context_valid[200]) errors++;
        // Deliberately inject a stale edge after the boundary: it must not read
        // the prior sample's context, so only the current-node self-loop counts.
        send(1,1,200);
        while(!(dut.slot==0 && dut.state==1)) @(negedge clk);
        checks++; if(dut.active_message) errors++;
        while(!out_event.valid) @(negedge clk);
        for(int c=0;c<OUT_CH;c++) begin checks++; if(outputs[c] !== expected[0][8*c +: 8]) errors++; end
        $display("INT8_CONTEXT layer=%0d checks=%0d errors=%0d",LAYER,checks,errors);
        if(errors) $fatal(1,"CONTEXT FAIL"); $finish;
    end
    initial begin #1000000; $fatal(1,"watchdog"); end
endmodule
