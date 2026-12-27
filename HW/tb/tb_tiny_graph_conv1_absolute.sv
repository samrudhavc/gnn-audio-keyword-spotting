`timescale 1ns / 1ps
import graph_pkg::*;
module tb_tiny_graph_conv1_absolute;
    parameter integer CAPACITY=12000;
    parameter string WEIGHTS_PATH="../../../mem_tiny/conv_1_weights.mem";
    logic clk=0, reset=1;
    always #5 clk=~clk;
    event_type in_event, out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic ready, busy;
    logic [15:0] out_t_feature, out_f_feature;
    logic [7:0] out_features [0:7];
    logic [31:0] events [0:CAPACITY-1], features [0:CAPACITY-1];
    logic [356:0] edges [0:CAPACITY-1];
    logic [63:0] expected [0:CAPACITY-1];
    string dir, filename;
    integer n, cycles=0, accepted=0, received=0, samples=0, edge_count=0;
    integer numerical_errors=0, protocol_errors=0, checks=0;
    integer start_cycle, latency, min_latency=1000000, max_latency=0, latency_sum=0;
    integer first_accept=-1, last_accept=-1;
    always @(posedge clk) cycles <= cycles+1;
    tiny_graph_conv1_absolute #(.WEIGHTS_PATH(WEIGHTS_PATH)) dut (
        .clk(clk), .reset(reset), .in_event(in_event), .ready(ready), .busy(busy),
        .out_event(out_event), .out_edges(out_edges), .out_t_feature(out_t_feature),
        .out_f_feature(out_f_feature), .out_features(out_features)
    );
    initial begin
        if (!$value$plusargs("DIR=%s",dir) || !$value$plusargs("N=%d",n)) $fatal(1,"DIR and N required");
        filename={dir,"/events.mem"}; $readmemh(filename,events,0,n-1);
        filename={dir,"/edges.mem"}; $readmemh(filename,edges,0,n-1);
        filename={dir,"/features.mem"}; $readmemh(filename,features,0,n-1);
        filename={dir,"/integer.mem"}; $readmemh(filename,expected,0,n-1);
        in_event='0; repeat(3) @(negedge clk); reset=0;
        for (int i=0;i<n;i++) begin
            while (!ready) @(negedge clk);
            in_event=events[i];
            start_cycle=cycles; if (first_accept<0) first_accept=cycles; last_accept=cycles;
            accepted++;
            @(negedge clk); in_event='0;
            while (!out_event.valid) begin
                if (ready || !busy) begin protocol_errors++; if (protocol_errors<10) $display("premature ready event=%0d",i); end
                @(negedge clk);
            end
            latency=cycles-start_cycle; latency_sum+=latency;
            if(latency<min_latency) min_latency=latency;
            if(latency>max_latency) max_latency=latency;
            received++; samples+=events[i][1];
            checks+=3;
            if (out_event !== event_type'(events[i])) protocol_errors++;
            if (out_edges !== edges[i]) begin numerical_errors++; if(numerical_errors<10) $display("edge mismatch event=%0d",i); end
            if ({out_t_feature,out_f_feature} !== features[i]) begin numerical_errors++; if(numerical_errors<10) $display("feature mismatch event=%0d expected=%h got=%h%h",i,features[i],out_t_feature,out_f_feature); end
            for(int s=0;s<MAX_EDGES;s++) edge_count+=edges[i][s*17];
            for(int c=0;c<8;c++) begin
                checks++;
                if(out_features[c] !== expected[i][8*c +: 8]) begin numerical_errors++; if(numerical_errors<10) $display("conv mismatch event=%0d channel=%0d expected=%0d got=%0d",i,c,expected[i][8*c +: 8],out_features[c]); end
            end
        end
        repeat(3) @(negedge clk);
        if(out_event.valid || accepted!=received) protocol_errors++;
        $display("INTEGRATED samples=%0d events=%0d edges=%0d outputs=%0d checks=%0d numerical_errors=%0d protocol_errors=%0d latency_min=%0d latency_max=%0d latency_avg=%0.2f accept_interval_avg=%0.2f",samples,received,edge_count,received*8,checks,numerical_errors,protocol_errors,min_latency,max_latency,real'(latency_sum)/received,n>1 ? real'(last_accept-first_accept)/(n-1) : 0.0);
        if(numerical_errors || protocol_errors) $fatal(1,"INTEGRATED FAILED");
        $finish;
    end
    initial begin #40000000; $fatal(1,"timeout"); end
endmodule
