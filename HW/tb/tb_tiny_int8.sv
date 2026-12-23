`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_int8;
    parameter int LAYER=2;
    localparam int IN_CH=LAYER==2 ? 8 : LAYER==3 ? 16 : 32;
    localparam int OUT_CH=IN_CH*2;
    localparam int ZI=LAYER==2 ? 123 : LAYER==3 ? 147 : 135;
    localparam int ZW=LAYER==2 ? 131 : LAYER==3 ? 114 : 119;
    localparam int ZO=LAYER==2 ? 147 : LAYER==3 ? 135 : 118;
    localparam longint SCALE=LAYER==2 ? 261778656 : LAYER==3 ? 302987200 : 263328320;
    localparam longint MULT=LAYER==2 ? 62865412 : LAYER==3 ? 45890364 : 48936452;
    parameter string WEIGHTS_PATH="../../../mem_tiny/conv_2_weights.mem";
    parameter int CAPACITY=12000;
    logic clk=0, reset=1; always #5 clk=~clk;
    event_type in_event,out_event;
    edge_type [MAX_EDGES-1:0] in_edges,out_edges;
    logic [7:0] in_features[0:IN_CH-1],out_features[0:OUT_CH-1];
    logic ready,busy;
    logic [31:0] events[0:CAPACITY-1];
    logic [356:0] edges[0:CAPACITY-1];
    logic [IN_CH*8-1:0] input_mem[0:CAPACITY-1];
    logic [OUT_CH*8-1:0] expected[0:CAPACITY-1];
    string base, refs, filename;
    integer n, errors=0, checks=0, cycles=0, latency=0, minlat=999999, maxlat=0, total=0;
    convolution_tiny_int8 #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(in_features),
        .ready(ready),.busy(busy),.out_event(out_event),.out_edges(out_edges),.out_features(out_features));
    always @(posedge clk) cycles<=cycles+1;
    initial begin
        if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("N=%d",n)) $fatal(1,"BASE, REFS, N required");
        filename={base,"/events.mem"}; $readmemh(filename,events,0,n-1);
        filename={base,"/edges.mem"}; $readmemh(filename,edges,0,n-1);
        if(LAYER==2) filename={base,"/integer.mem"};
        else if(LAYER==3) filename={refs,"/conv2.mem"};
        else filename={refs,"/conv3.mem"};
        $readmemh(filename,input_mem,0,n-1);
        if(LAYER==2) filename={refs,"/conv2.mem"};
        else if(LAYER==3) filename={refs,"/conv3.mem"};
        else filename={refs,"/conv4.mem"};
        $readmemh(filename,expected,0,n-1);
        in_event='0; in_edges='0;
        for(int c=0;c<IN_CH;c++) in_features[c]=0;
        repeat(3) @(negedge clk); reset=0;
        for(int i=0;i<n;i++) begin
            while(!ready) @(negedge clk);
            in_event=event_type'(events[i]); in_edges=edges[i];
            for(int c=0;c<IN_CH;c++) in_features[c]=input_mem[i][8*c +: 8];
            latency=cycles;
            @(negedge clk); in_event='0;
            while(!out_event.valid) @(negedge clk);
            latency=cycles-latency; total+=latency;
            if(latency<minlat) minlat=latency; if(latency>maxlat) maxlat=latency;
            checks++;
            if(out_event !== event_type'(events[i]) || out_edges !== edges[i]) begin errors++; if(errors<10) $display("METADATA event=%0d",i); end
            for(int c=0;c<OUT_CH;c++) begin
                checks++;
                if(out_features[c] !== expected[i][8*c +: 8]) begin
                    errors++; if(errors<10) $display("MISMATCH layer=%0d event=%0d channel=%0d expected=%0d got=%0d",LAYER,i,c,expected[i][8*c +: 8],out_features[c]);
                end
            end
        end
        $display("INT8 layer=%0d events=%0d checks=%0d errors=%0d latency_min=%0d max=%0d avg=%0.2f",LAYER,n,checks,errors,minlat,maxlat,real'(total)/n);
        if(errors) $fatal(1,"INT8 FAIL");
        $finish;
    end
    initial begin #500000000; $fatal(1,"timeout"); end
endmodule
