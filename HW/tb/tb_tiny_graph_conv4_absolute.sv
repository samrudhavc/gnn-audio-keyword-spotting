`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_conv4_absolute;
    parameter int CAPACITY=12000;
    parameter string W1="../../../mem_tiny/conv_1_weights.mem", W2="../../../mem_tiny/conv_2_weights.mem", W3="../../../mem_tiny/conv_3_weights.mem", W4="../../../mem_tiny/conv_4_weights.mem";
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,event1,event2,event3,out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic ready,busy;
    logic [7:0] f1[0:7],f2[0:15],f3[0:31],f4[0:63];
    logic [31:0] events[0:CAPACITY-1];
    logic [356:0] edges[0:CAPACITY-1];
    logic [63:0] e1[0:CAPACITY-1]; logic [127:0] e2[0:CAPACITY-1];
    logic [255:0] e3[0:CAPACITY-1]; logic [511:0] e4[0:CAPACITY-1];
    string base,refs,path;
    integer n,checks=0,errors=0,protocol_errors=0,cycles=0,start,latency,minlat=999999,maxlat=0,total=0;
    integer accepted=0,seen1=0,seen2=0,seen3=0,seen4=0;
    integer previous_start=-1,interval_sum=0,min_interval=999999,max_interval=0,interval;
    always @(posedge clk) cycles<=cycles+1;
    always @(posedge clk) if(!reset) begin
        if(ready === busy) protocol_errors<=protocol_errors+1;
        if(in_event.valid && ready) accepted<=accepted+1;
        if(event1.valid) seen1<=seen1+1;
        if(event2.valid) seen2<=seen2+1;
        if(event3.valid) seen3<=seen3+1;
        if(out_event.valid) seen4<=seen4+1;
    end
    tiny_graph_conv4_absolute #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),.conv1_event(event1),.conv2_event(event2),.conv3_event(event3),
        .conv1_features(f1),.conv2_features(f2),.conv3_features(f3),.out_event(out_event),.out_edges(out_edges),.out_features(f4));
    initial begin
        if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("N=%d",n)) $fatal(1,"missing arguments");
        path={base,"/events.mem"}; $readmemh(path,events,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,edges,0,n-1);
        path={base,"/integer.mem"}; $readmemh(path,e1,0,n-1);
        path={refs,"/conv2.mem"}; $readmemh(path,e2,0,n-1);
        path={refs,"/conv3.mem"}; $readmemh(path,e3,0,n-1);
        path={refs,"/conv4.mem"}; $readmemh(path,e4,0,n-1);
        in_event='0; repeat(3) @(negedge clk); reset=0;
        for(int i=0;i<n;i++) begin
            while(!ready) @(negedge clk);
            in_event=event_type'(events[i]); start=cycles;
            if(previous_start>=0) begin
                interval=start-previous_start; interval_sum+=interval;
                if(interval<min_interval) min_interval=interval;
                if(interval>max_interval) max_interval=interval;
            end
            previous_start=start;
            @(negedge clk); in_event='0;
            while(!event1.valid) @(negedge clk);
            checks++; if(event1 !== event_type'(events[i])) errors++;
            for(int c=0;c<8;c++) begin checks++; if(f1[c] !== e1[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv1 event=%0d channel=%0d",i,c); end end
            while(!event2.valid) @(negedge clk);
            checks++; if(event2 !== event_type'(events[i])) errors++;
            for(int c=0;c<16;c++) begin checks++; if(f2[c] !== e2[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv2 event=%0d channel=%0d",i,c); end end
            while(!event3.valid) @(negedge clk);
            checks++; if(event3 !== event_type'(events[i])) errors++;
            for(int c=0;c<32;c++) begin checks++; if(f3[c] !== e3[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv3 event=%0d channel=%0d",i,c); end end
            while(!out_event.valid) @(negedge clk);
            latency=cycles-start; total+=latency; if(latency<minlat)minlat=latency; if(latency>maxlat)maxlat=latency;
            checks++; if(out_event !== event_type'(events[i]) || out_edges !== edges[i]) errors++;
            for(int c=0;c<64;c++) begin checks++; if(f4[c] !== e4[i][8*c +: 8]) begin errors++; if(errors<10)$display("conv4 event=%0d channel=%0d expected=%0d got=%0d",i,c,e4[i][8*c +: 8],f4[c]); end end
        end
        repeat(2) @(posedge clk); #1;
        checks+=5;
        if(accepted!=n || seen1!=n || seen2!=n || seen3!=n || seen4!=n) protocol_errors++;
        $display("GRAPH_CONV4 events=%0d features=%0d checks=%0d numerical_errors=%0d protocol_errors=%0d stage_counts=%0d/%0d/%0d/%0d accepted=%0d latency_min=%0d max=%0d avg=%0.2f interval_min=%0d max=%0d avg=%0.2f",n,n*64,checks,errors,protocol_errors,seen1,seen2,seen3,seen4,accepted,minlat,maxlat,real'(total)/n,min_interval,max_interval,n>1 ? real'(interval_sum)/(n-1) : 0.0);
        if(errors || protocol_errors) $fatal(1,"GRAPH_CONV4 FAIL"); $finish;
    end
    initial begin #1000000000; $fatal(1,"watchdog"); end
endmodule
