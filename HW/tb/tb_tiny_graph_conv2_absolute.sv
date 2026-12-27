`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_conv2_absolute;
    parameter integer CAPACITY=12000;
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,conv1_event,out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic ready,busy;
    logic [7:0] features1[0:7],features2[0:15];
    logic [31:0] events[0:CAPACITY-1];
    logic [356:0] edges[0:CAPACITY-1];
    logic [63:0] expected1[0:CAPACITY-1];
    logic [127:0] expected2[0:CAPACITY-1];
    string base,refs,path;
    integer n,checks=0,errors=0,cycles=0,start,latency,minlat=999999,maxlat=0,total=0;
    always @(posedge clk) cycles<=cycles+1;
    tiny_graph_conv2_absolute #(.CONV1_WEIGHTS("../../../mem_tiny/conv_1_weights.mem"),.CONV2_WEIGHTS("../../../mem_tiny/conv_2_weights.mem")) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),.conv1_event(conv1_event),.conv1_features(features1),
        .out_event(out_event),.out_edges(out_edges),.out_features(features2));
    initial begin
        if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("N=%d",n)) $fatal(1,"missing arguments");
        path={base,"/events.mem"}; $readmemh(path,events,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,edges,0,n-1);
        path={base,"/integer.mem"}; $readmemh(path,expected1,0,n-1);
        path={refs,"/conv2.mem"}; $readmemh(path,expected2,0,n-1);
        in_event='0; repeat(3) @(negedge clk); reset=0;
        for(int i=0;i<n;i++) begin
            while(!ready) @(negedge clk);
            in_event=event_type'(events[i]); start=cycles;
            @(negedge clk); in_event='0;
            while(!conv1_event.valid) @(negedge clk);
            checks++;
            if(conv1_event !== event_type'(events[i])) begin errors++; if(errors<10) $display("CONV1 EVENT %0d",i); end
            for(int c=0;c<8;c++) begin
                checks++; if(features1[c] !== expected1[i][8*c +: 8]) begin errors++; if(errors<10) $display("CONV1 event=%0d channel=%0d",i,c); end
            end
            while(!out_event.valid) @(negedge clk);
            latency=cycles-start; total+=latency; if(latency<minlat)minlat=latency; if(latency>maxlat)maxlat=latency;
            checks++;
            if(out_event !== event_type'(events[i]) || out_edges !== edges[i]) begin errors++; if(errors<10) $display("CONV2 EVENT %0d",i); end
            for(int c=0;c<16;c++) begin
                checks++; if(features2[c] !== expected2[i][8*c +: 8]) begin errors++; if(errors<10) $display("CONV2 event=%0d channel=%0d expected=%0d got=%0d",i,c,expected2[i][8*c +: 8],features2[c]); end
            end
        end
        $display("GRAPH_CONV2 events=%0d checks=%0d errors=%0d latency_min=%0d max=%0d avg=%0.2f",n,checks,errors,minlat,maxlat,real'(total)/n);
        if(errors) $fatal(1,"GRAPH_CONV2 FAIL");
        $finish;
    end
    initial begin #500000000; $fatal(1,"watchdog"); end
endmodule
