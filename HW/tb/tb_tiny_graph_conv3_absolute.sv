`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_conv3_absolute;
    parameter int CAPACITY=12000;
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,event1,event2,out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic ready,busy;
    logic [7:0] f1[0:7],f2[0:15],f3[0:31];
    logic [31:0] events[0:CAPACITY-1];
    logic [356:0] edges[0:CAPACITY-1];
    logic [63:0] e1[0:CAPACITY-1];
    logic [127:0] e2[0:CAPACITY-1];
    logic [255:0] e3[0:CAPACITY-1];
    string base,refs,path;
    integer n,checks=0,errors=0,cycles=0,start,latency,minlat=999999,maxlat=0,total=0;
    always @(posedge clk) cycles<=cycles+1;
    tiny_graph_conv3_absolute #(.CONV1_WEIGHTS("../../../mem_tiny/conv_1_weights.mem"),.CONV2_WEIGHTS("../../../mem_tiny/conv_2_weights.mem"),.CONV3_WEIGHTS("../../../mem_tiny/conv_3_weights.mem")) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),.conv1_event(event1),.conv2_event(event2),
        .conv1_features(f1),.conv2_features(f2),.out_event(out_event),.out_edges(out_edges),.out_features(f3));
    initial begin
        if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("N=%d",n)) $fatal(1,"missing arguments");
        path={base,"/events.mem"}; $readmemh(path,events,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,edges,0,n-1);
        path={base,"/integer.mem"}; $readmemh(path,e1,0,n-1);
        path={refs,"/conv2.mem"}; $readmemh(path,e2,0,n-1);
        path={refs,"/conv3.mem"}; $readmemh(path,e3,0,n-1);
        in_event='0; repeat(3) @(negedge clk); reset=0;
        for(int i=0;i<n;i++) begin
            while(!ready) @(negedge clk);
            in_event=event_type'(events[i]); start=cycles;
            @(negedge clk); in_event='0;
            while(!event1.valid) @(negedge clk);
            checks++; if(event1 !== event_type'(events[i])) errors++;
            for(int c=0;c<8;c++) begin checks++; if(f1[c] !== e1[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv1 event=%0d channel=%0d",i,c); end end
            while(!event2.valid) @(negedge clk);
            checks++; if(event2 !== event_type'(events[i])) errors++;
            for(int c=0;c<16;c++) begin checks++; if(f2[c] !== e2[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv2 event=%0d channel=%0d",i,c); end end
            while(!out_event.valid) @(negedge clk);
            latency=cycles-start; total+=latency; if(latency<minlat)minlat=latency; if(latency>maxlat)maxlat=latency;
            checks++; if(out_event !== event_type'(events[i]) || out_edges !== edges[i]) errors++;
            for(int c=0;c<32;c++) begin checks++; if(f3[c] !== e3[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv3 event=%0d channel=%0d expected=%0d got=%0d",i,c,e3[i][8*c +: 8],f3[c]); end end
        end
        $display("GRAPH_CONV3 events=%0d checks=%0d errors=%0d latency_min=%0d max=%0d avg=%0.2f",n,checks,errors,minlat,maxlat,real'(total)/n);
        if(errors) $fatal(1,"GRAPH_CONV3 FAIL"); $finish;
    end
    initial begin #500000000; $fatal(1,"watchdog"); end
endmodule
