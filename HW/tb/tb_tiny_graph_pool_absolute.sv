`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_pool_absolute;
    parameter int CAPACITY=12000, SAMPLE_CAPACITY=64;
    parameter string W1="../../../mem_tiny/conv_1_weights.mem",W2="../../../mem_tiny/conv_2_weights.mem",W3="../../../mem_tiny/conv_3_weights.mem",W4="../../../mem_tiny/conv_4_weights.mem";
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,conv4_event;
    logic ready,busy,pooled_valid,pooled_ready,pooled_error;
    logic [7:0] conv4_features[0:63],pooled_features[0:63];
    logic [31:0] events[0:CAPACITY-1];
    logic [63:0] expected_conv1[0:CAPACITY-1];
    logic [127:0] expected_conv2[0:CAPACITY-1];
    logic [255:0] expected_conv3[0:CAPACITY-1];
    logic [511:0] expected_conv4[0:CAPACITY-1],expected_pool[0:SAMPLE_CAPACITY-1];
    logic [511:0] packed_pool,held;
    string base,refs,poolref,path,outfile;
    integer n,nsamples,checks=0,errors=0,cycles=0,sample=0,fd=0;
    integer start,first_start,last_start=-1,interval_sum=0,pool_start,latency,total_pool=0,min_pool=999999,max_pool=0;
    integer sample_start=0,sample_cycles,total_sample=0,min_sample=999999999,max_sample=0;
    logic new_sample=1;
    logic seen_conv1,seen_conv2,seen_conv3;
    always @(posedge clk) cycles<=cycles+1;
    tiny_graph_pool_absolute #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) dut(
        .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),.conv4_event(conv4_event),.conv4_features(conv4_features),
        .pooled_valid(pooled_valid),.pooled_ready(pooled_ready),.pooled_error(pooled_error),.pooled_features(pooled_features));
    initial begin
        if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("POOL=%s",poolref)||!$value$plusargs("N=%d",n)||!$value$plusargs("S=%d",nsamples)) $fatal(1,"missing arguments");
        path={base,"/events.mem"}; $readmemh(path,events,0,n-1);
        path={base,"/integer.mem"}; $readmemh(path,expected_conv1,0,n-1);
        path={refs,"/conv2.mem"}; $readmemh(path,expected_conv2,0,n-1);
        path={refs,"/conv3.mem"}; $readmemh(path,expected_conv3,0,n-1);
        path={refs,"/conv4.mem"}; $readmemh(path,expected_conv4,0,n-1);
        path={poolref,"/pooled.mem"}; $readmemh(path,expected_pool,0,nsamples-1);
        if($value$plusargs("OUT=%s",outfile)) begin fd=$fopen(outfile,"w"); if(!fd)$fatal(1,"cannot open output"); end
        in_event='0; pooled_ready=0; repeat(3) @(negedge clk); reset=0;
        first_start=cycles;
        for(int i=0;i<n;i++) begin
            while(!ready) @(negedge clk);
            in_event=event_type'(events[i]); start=cycles;
            if(new_sample) begin sample_start=cycles; new_sample=0; end
            if(last_start>=0) interval_sum+=start-last_start;
            last_start=start;
            @(negedge clk); in_event='0;
            seen_conv1=0; seen_conv2=0; seen_conv3=0;
            while(!conv4_event.valid) begin
                @(negedge clk);
                if(dut.graph_conv4.conv1_event.valid) begin
                    checks++;
                    if(seen_conv1 || dut.graph_conv4.conv1_event !== event_type'(events[i])) errors++;
                    seen_conv1=1;
                    for(int c=0;c<8;c++) begin
                        checks++;
                        if(dut.graph_conv4.conv1_features[c] !== expected_conv1[i][8*c +: 8]) begin
                            errors++; if(errors<10)$display("CONV1 mismatch event=%0d channel=%0d",i,c);
                        end
                    end
                end
                if(dut.graph_conv4.conv2_event.valid) begin
                    checks++;
                    if(seen_conv2 || dut.graph_conv4.conv2_event !== event_type'(events[i])) errors++;
                    seen_conv2=1;
                    for(int c=0;c<16;c++) begin
                        checks++;
                        if(dut.graph_conv4.conv2_features[c] !== expected_conv2[i][8*c +: 8]) begin
                            errors++; if(errors<10)$display("CONV2 mismatch event=%0d channel=%0d",i,c);
                        end
                    end
                end
                if(dut.graph_conv4.conv3_event.valid) begin
                    checks++;
                    if(seen_conv3 || dut.graph_conv4.conv3_event !== event_type'(events[i])) errors++;
                    seen_conv3=1;
                    for(int c=0;c<32;c++) begin
                        checks++;
                        if(dut.graph_conv4.conv3_features[c] !== expected_conv3[i][8*c +: 8]) begin
                            errors++; if(errors<10)$display("CONV3 mismatch event=%0d channel=%0d",i,c);
                        end
                    end
                end
            end
            checks+=3;
            if(!seen_conv1 || !seen_conv2 || !seen_conv3) begin
                errors++; if(errors<10)$display("missing intermediate output event=%0d seen=%0d%0d%0d",i,seen_conv1,seen_conv2,seen_conv3);
            end
            checks++; if(conv4_event !== event_type'(events[i])) errors++;
            for(int c=0;c<64;c++) begin checks++; if(conv4_features[c] !== expected_conv4[i][8*c +: 8]) begin errors++; if(errors<10)$display("CONV4 mismatch event=%0d channel=%0d",i,c); end end
            if(events[i][1]) begin
                pool_start=cycles;
                while(!pooled_valid) @(negedge clk);
                latency=cycles-pool_start; total_pool+=latency;
                if(latency<min_pool)min_pool=latency; if(latency>max_pool)max_pool=latency;
                sample_cycles=cycles-sample_start; total_sample+=sample_cycles;
                if(sample_cycles<min_sample)min_sample=sample_cycles; if(sample_cycles>max_sample)max_sample=sample_cycles;
                checks+=2; if(pooled_error || ready) errors++;
                for(int c=0;c<64;c++) begin
                    packed_pool[8*c +: 8]=pooled_features[c];
                    checks++; if(pooled_features[c] !== expected_pool[sample][8*c +: 8]) begin errors++; if(errors<10)$display("POOL mismatch sample=%0d channel=%0d expected=%0d got=%0d",sample,c,expected_pool[sample][8*c +: 8],pooled_features[c]); end
                end
                held=packed_pool;
                repeat(5) begin @(negedge clk); checks+=2; if(!pooled_valid || ready || pooled_error) errors++; for(int c=0;c<64;c++) if(pooled_features[c] !== held[8*c +: 8]) errors++; end
                if(fd) $fdisplay(fd,"%h",packed_pool);
                pooled_ready=1; @(negedge clk); pooled_ready=0; sample++; new_sample=1;
            end
        end
        if(fd)$fclose(fd);
        checks++; if(sample!=nsamples) errors++;
        $display("GRAPH_POOL events=%0d samples=%0d checks=%0d errors=%0d pool_latency_min=%0d max=%0d avg=%0.2f sample_latency_min=%0d max=%0d avg=%0.2f total_cycles=%0d acceptance_interval_avg=%0.2f",n,sample,checks,errors,min_pool,max_pool,real'(total_pool)/sample,min_sample,max_sample,real'(total_sample)/sample,cycles-first_start,n>1?real'(interval_sum)/(n-1):0.0);
        if(errors) $fatal(1,"GRAPH_POOL FAIL"); $finish;
    end
    initial begin #1000000000; $fatal(1,"watchdog"); end
endmodule
