`timescale 1ns/1ps
import graph_pkg::*;
module tb_int8_bram_generalized_equiv #(
    parameter int LAYER=2,
    parameter int CAPACITY=12000,
    parameter string WEIGHTS_PATH="conv_2_weights.mem"
);
    localparam int IN_CH=LAYER==2?8:LAYER==3?16:32;
    localparam int OUT_CH=IN_CH*2;
    localparam int ZI=LAYER==2?123:LAYER==3?147:135;
    localparam int ZW=LAYER==2?131:LAYER==3?114:119;
    localparam int ZO=LAYER==2?147:LAYER==3?135:118;
    localparam longint SCALE=LAYER==2?261778656:LAYER==3?302987200:263328320;
    localparam longint MULT=LAYER==2?62865412:LAYER==3?45890364:48936452;
    logic clk=0,reset=1;
    always #5 clk=~clk;
    event_type in_event,out_gold,out_bram;
    edge_type [MAX_EDGES-1:0] in_edges,edges_gold,edges_bram;
    logic [7:0] in_features[0:IN_CH-1],features_gold[0:OUT_CH-1],features_bram[0:OUT_CH-1];
    logic ready_gold,busy_gold,ready_bram,busy_bram;
    logic [31:0] event_words[0:CAPACITY-1];
    logic [356:0] edge_words[0:CAPACITY-1];
    logic [IN_CH*8-1:0] input_words[0:CAPACITY-1];
    logic [OUT_CH*8-1:0] expected[0:CAPACITY-1];
    string base,refs,path;
    integer n,errors=0,checks=0,cycle=0,accepted_cycle,latency_sum=0,latency_min=1000000,latency_max=0;
    integer accepted=0,outputs=0,samples=0,accept_interval_sum=0,last_accept=-1;
    bit done=0;
    event_type decoded_event;

    convolution_tiny_int8 #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) gold(
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(in_features),.ready(ready_gold),.busy(busy_gold),.out_event(out_gold),.out_edges(edges_gold),.out_features(features_gold));
    convolution_tiny_int8_bram_generalized #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) bram(
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(in_features),.ready(ready_bram),.busy(busy_bram),.out_event(out_bram),.out_edges(edges_bram),.out_features(features_bram));

    always @(posedge clk) begin
        cycle<=cycle+1;
        if(!reset) begin
            checks++;
            if(ready_gold!==ready_bram || busy_gold!==busy_bram || ready_gold===busy_gold) begin
                errors++; if(errors<10) $display("HANDSHAKE layer=%0d cycle=%0d gold=%b/%b bram=%b/%b",LAYER,cycle,ready_gold,busy_gold,ready_bram,busy_bram);
            end
            if(in_event.valid && ready_gold && ready_bram) begin
                accepted++;
                accepted_cycle=cycle;
                if(last_accept>=0) accept_interval_sum += cycle-last_accept;
                last_accept=cycle;
            end
            if(out_gold.valid || out_bram.valid) begin
                checks++;
                if(out_gold.valid!==out_bram.valid) begin errors++; $display("VALID_SKEW layer=%0d cycle=%0d",LAYER,cycle); end
            end
        end
    end

    task automatic submit(input integer idx);
        integer start_cycle;
        begin
            while(!ready_gold || !ready_bram) @(negedge clk);
            in_event=event_type'(event_words[idx]); in_edges=edge_words[idx];
            for(int c=0;c<IN_CH;c++) in_features[c]=input_words[idx][8*c+:8];
            start_cycle=cycle;
            @(negedge clk); in_event='0; in_edges='0;
            while(!out_gold.valid && !out_bram.valid) @(negedge clk);
            checks++;
            if(out_gold!==out_bram || edges_gold!==edges_bram) begin errors++; if(errors<10)$display("META layer=%0d event=%0d",LAYER,idx); end
            for(int c=0;c<OUT_CH;c++) begin
                checks++;
                if(features_gold[c]!==features_bram[c]) begin errors++; if(errors<10)$display("PAIR layer=%0d event=%0d channel=%0d",LAYER,idx,c); end
                if(features_bram[c]!==expected[idx][8*c+:8]) begin errors++; if(errors<10)$display("REF layer=%0d event=%0d channel=%0d expected=%0d got=%0d",LAYER,idx,c,expected[idx][8*c+:8],features_bram[c]); end
            end
            outputs++;
            if(cycle-start_cycle<latency_min) latency_min=cycle-start_cycle;
            if(cycle-start_cycle>latency_max) latency_max=cycle-start_cycle;
            latency_sum += cycle-start_cycle;
        end
    endtask

    initial begin
        if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("N=%d",n)) $fatal(1,"BASE, REFS, N required");
        if(n<1||n>CAPACITY) $fatal(1,"capacity");
        path={base,"/events.mem"}; $readmemh(path,event_words,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,edge_words,0,n-1);
        if(LAYER==2) path={base,"/integer.mem"}; else if(LAYER==3) path={refs,"/conv2.mem"}; else path={refs,"/conv3.mem"};
        $readmemh(path,input_words,0,n-1);
        if(LAYER==2) path={refs,"/conv2.mem"}; else if(LAYER==3) path={refs,"/conv3.mem"}; else path={refs,"/conv4.mem"};
        $readmemh(path,expected,0,n-1);
        for(int i=0;i<n;i++) begin
            decoded_event = event_type'(event_words[i]);
            if(decoded_event.is_last) samples++;
        end
        in_event='0; in_edges='0; foreach(in_features[c]) in_features[c]=0;
        repeat(3) @(negedge clk); reset=0;
        for(int i=0;i<n;i++) submit(i);
        $display("INT8_BRAM_GENERAL layer=%0d samples=%0d events=%0d accepted=%0d outputs=%0d feature_pairs=%0d checks=%0d errors=%0d latency_min=%0d max=%0d avg=%0.2f accept_interval_avg=%0.2f cycles=%0d",
            LAYER,samples,n,accepted,outputs,n*OUT_CH,checks,errors,latency_min,latency_max,real'(latency_sum)/n,accepted>1?real'(accept_interval_sum)/(accepted-1):0.0,cycle);
        if(errors) $fatal(1,"generalized INT8 equivalence failure");
        done=1; $finish;
    end
    initial begin #500000000; if(!done)$fatal(1,"generalized INT8 watchdog"); end
endmodule
