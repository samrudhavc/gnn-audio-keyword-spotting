`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_int8_reset;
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
    logic [7:0] input_features[0:IN_CH-1],output_features[0:OUT_CH-1];
    logic ready,busy;
    logic [31:0] events[0:28];
    logic [356:0] edges[0:28];
    logic [IN_CH*8-1:0] inputs[0:28];
    logic [OUT_CH*8-1:0] expected[0:28];
    integer checks=0,errors=0;
    convolution_tiny_int8 #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) dut (
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(input_features),
        .ready(ready),.busy(busy),.out_event(out_event),.out_edges(out_edges),.out_features(output_features));
    task automatic send(input integer i);
        while(!ready) @(negedge clk);
        in_event=event_type'(events[i]); in_edges=edges[i];
        for(int c=0;c<IN_CH;c++) input_features[c]=inputs[i][8*c +: 8];
        @(negedge clk); in_event='0;
    endtask
    task automatic first;
        send(0);
        while(!out_event.valid) @(negedge clk);
        checks++;
        if(out_event !== event_type'(events[0]) || out_edges !== edges[0]) errors++;
        for(int c=0;c<OUT_CH;c++) begin checks++; if(output_features[c] !== expected[0][8*c +: 8]) errors++; end
        @(negedge clk);
    endtask
    initial begin
        $readmemh("../../tiny_conv1_work/directed/events.mem",events);
        $readmemh("../../tiny_conv1_work/directed/edges.mem",edges);
        if(LAYER==2) begin $readmemh("../../tiny_conv1_work/directed/integer.mem",inputs); $readmemh("../directed/conv2.mem",expected); end
        else if(LAYER==3) begin $readmemh("../directed/conv2.mem",inputs); $readmemh("../directed/conv3.mem",expected); end
        else begin $readmemh("../directed/conv3.mem",inputs); $readmemh("../directed/conv4.mem",expected); end
        in_event='0; in_edges='0; for(int c=0;c<IN_CH;c++) input_features[c]=0;
        repeat(3) @(negedge clk); reset=0;
        first(); send(1); repeat(4) @(negedge clk);
        checks++; if(ready || !busy) errors++;
        reset=1; @(negedge clk); reset=0;
        repeat(1600) begin @(negedge clk); checks++; if(out_event.valid) errors++; end
        checks++; if(!ready || busy) errors++;
        first();
        reset=1; @(negedge clk); reset=0; @(negedge clk);
        checks++; if(!ready || busy || out_event.valid) errors++;
        $display("INT8_RESET layer=%0d checks=%0d errors=%0d",LAYER,checks,errors);
        if(errors) $fatal(1,"INT8_RESET FAIL");
        $finish;
    end
    initial begin #100000; $fatal(1,"watchdog"); end
endmodule
