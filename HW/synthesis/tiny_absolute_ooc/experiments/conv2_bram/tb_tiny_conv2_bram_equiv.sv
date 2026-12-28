`timescale 1ns/1ps
import graph_pkg::*;

module tb_tiny_conv2_bram_equiv #(
    parameter string WEIGHTS_PATH = "conv_2_weights.mem",
    parameter int CAPACITY = 12000
);
    logic clk=0, reset=1;
    always #5 clk=~clk;
    event_type in_event, out_orig, out_bram;
    edge_type [MAX_EDGES-1:0] in_edges, edges_orig, edges_bram;
    logic [7:0] in_features[0:7], features_orig[0:15], features_bram[0:15];
    logic ready_orig,busy_orig,ready_bram,busy_bram;
    logic read_enable;
    logic [9:0] read_address;
    logic [63:0] read_data;
    logic read_valid;

    logic [31:0] events[0:CAPACITY-1];
    logic [356:0] edge_words[0:CAPACITY-1];
    logic [63:0] inputs[0:CAPACITY-1];
    logic [127:0] expected[0:CAPACITY-1];
    string base, refs, path;
    integer n, errors=0, checks=0, cycles=0;
    integer latency_orig_min=1000000, latency_orig_max=0, latency_orig_sum=0;
    integer latency_bram_min=1000000, latency_bram_max=0, latency_bram_sum=0;
    integer accepted=0, outputs=0;
    bit done=0;

    convolution_tiny_int8 #(.INPUT_FEATURES(8),.OUTPUT_FEATURES(16),
        .INPUT_ZERO(123),.WEIGHT_ZERO(131),.OUTPUT_ZERO(147),
        .INPUT_SCALE_Q32(261778656),.MULTIPLIER_Q32(62865412),
        .WEIGHTS_PATH(WEIGHTS_PATH)) golden (
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(in_features),
        .ready(ready_orig),.busy(busy_orig),.out_event(out_orig),.out_edges(edges_orig),.out_features(features_orig));

    convolution_tiny_int8_bram #(.INPUT_FEATURES(8),.OUTPUT_FEATURES(16),
        .INPUT_ZERO(123),.WEIGHT_ZERO(131),.OUTPUT_ZERO(147),
        .INPUT_SCALE_Q32(261778656),.MULTIPLIER_Q32(62865412),
        .WEIGHTS_PATH(WEIGHTS_PATH)) experiment (
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(in_features),
        .ready(ready_bram),.busy(busy_bram),.context_read_enable(read_enable),
        .context_read_address(read_address),.context_read_data(read_data),.context_read_valid(read_valid),
        .out_event(out_bram),.out_edges(edges_bram),.out_features(features_bram));

    always @(posedge clk) cycles <= cycles+1;

    task automatic compare_outputs(input integer index, input bit use_reference);
        integer t1;
        begin
            while (!out_orig.valid && !out_bram.valid) @(negedge clk);
            t1=cycles;
            checks++;
            if (out_orig.valid !== out_bram.valid) begin
                errors++; $display("VALID_SKEW event=%0d original=%b bram=%b",index,out_orig.valid,out_bram.valid);
            end
            if (out_orig !== out_bram || edges_orig !== edges_bram) begin
                errors++;
                if (errors<20) $display("PAIR_METADATA event=%0d original=%h bram=%h",index,out_orig,out_bram);
            end
            for (int c=0;c<16;c++) begin
                checks++;
                if (features_orig[c] !== features_bram[c]) begin
                    errors++;
                    if(errors<20) $display("PAIR_FEATURE event=%0d channel=%0d original=%0d bram=%0d",index,c,features_orig[c],features_bram[c]);
                end
                if (use_reference && features_bram[c] !== expected[index][8*c +: 8]) begin
                    errors++;
                    if(errors<20) $display("REF_FEATURE event=%0d channel=%0d expected=%0d got=%0d",index,c,expected[index][8*c +: 8],features_bram[c]);
                end
            end
            outputs++;
            if(use_reference) begin
                latency_orig_sum += t1 - accepted;
                latency_bram_sum += t1 - accepted;
                if (t1-accepted<latency_orig_min) latency_orig_min=t1-accepted;
                if (t1-accepted>latency_orig_max) latency_orig_max=t1-accepted;
                if (t1-accepted<latency_bram_min) latency_bram_min=t1-accepted;
                if (t1-accepted>latency_bram_max) latency_bram_max=t1-accepted;
            end
        end
    endtask

    task automatic manual_send(input integer f, input bit last, input bit use_edge,
                               input integer edge_slot, input integer dt, input integer ident);
        begin
            while (!ready_orig || !ready_bram) @(negedge clk);
            in_event='0;
            in_event.t=20'(1000+ident);
            in_event.f=10'(f);
            in_event.is_last=last;
            in_event.valid=1'b1;
            in_edges='0;
            if(use_edge) begin
                in_edges[edge_slot].is_connected=1'b1;
                in_edges[edge_slot].dt=20'(dt);
            end
            for(int c=0;c<8;c++) in_features[c]=8'((ident*29)+(c*31)+7);
            accepted=cycles;
            @(negedge clk);
            // Change the input while busy and hold valid briefly. Neither
            // engine may accept it until ready; withdraw it before then.
            in_event='0; in_event.t=20'(7000+ident); in_event.f=10'd699; in_event.valid=1'b1;
            in_edges='0;
            repeat(2) @(negedge clk);
            checks++;
            if(ready_orig || ready_bram || !busy_orig || !busy_bram) begin
                errors++; $display("BUSY_HANDSHAKE ident=%0d",ident);
            end
            in_event='0;
            compare_outputs(ident,1'b0);
        end
    endtask

    task automatic reset_active_and_check;
        begin
            while (!ready_orig || !ready_bram) @(negedge clk);
            in_event='0; in_event.t=20'd4000; in_event.f=10'd60; in_event.valid=1'b1;
            in_edges='0; in_edges[20].is_connected=1'b1; in_edges[20].dt=20'd5000;
            for(int c=0;c<8;c++) in_features[c]=8'(211-c*17);
            @(negedge clk); in_event='0; in_edges='0;
            repeat(3) @(negedge clk);
            reset=1'b1;
            repeat(2) @(negedge clk);
            checks++;
            if(out_orig.valid || out_bram.valid) begin errors++; $display("RESET_ACTIVE_OUTPUT"); end
            reset=1'b0;
            // Address 50 still contains payload, but reset cleared its valid bit.
            manual_send(60,1'b1,1'b1,20,5000,901);
        end
    endtask

    task automatic send_fixture(input integer i);
        begin
            while (!ready_orig || !ready_bram) @(negedge clk);
            in_event=event_type'(events[i]);
            in_edges=edge_words[i];
            for(int c=0;c<8;c++) in_features[c]=inputs[i][8*c +: 8];
            accepted=cycles;
            @(negedge clk); in_event='0; in_edges='0;
            compare_outputs(i,1'b1);
        end
    endtask

    task automatic send_pair_only(input integer index);
        begin
            while (!ready_orig || !ready_bram) @(negedge clk);
            accepted=cycles;
            @(negedge clk); in_event='0; in_edges='0;
            compare_outputs(index,1'b0);
        end
    endtask

    initial begin
        if(!$value$plusargs("BASE=%s",base) || !$value$plusargs("REFS=%s",refs) || !$value$plusargs("N=%d",n))
            $fatal(1,"BASE, REFS and N plusargs are required");
        if(n<1 || n>CAPACITY) $fatal(1,"fixture count outside capacity");
        path={base,"/events.mem"}; $readmemh(path,events,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,edge_words,0,n-1);
        path={base,"/integer.mem"}; $readmemh(path,inputs,0,n-1);
        path={refs,"/conv2.mem"}; $readmemh(path,expected,0,n-1);
        in_event='0; in_edges='0;
        for(int c=0;c<8;c++) in_features[c]=0;
        repeat(3) @(negedge clk); reset=0;

        // Sample boundary: event at channel 60 can read prior channel 50;
        // its final marker clears validity. A later event sees no stale row.
        manual_send(50,1'b0,1'b0,0,0,801);
        manual_send(60,1'b1,1'b1,20,5000,802);
        manual_send(60,1'b1,1'b1,20,5000,803);
        // Active reset abandons an in-flight message and invalidates payload.
        manual_send(50,1'b0,1'b0,0,0,900);
        reset_active_and_check();

        for(int i=0;i<n;i++) send_fixture(i);

        $display("CONV2_BRAM_EQUIV n=%0d outputs=%0d checks=%0d errors=%0d original_latency_min=%0d max=%0d avg=%0.2f bram_latency_min=%0d max=%0d avg=%0.2f",
            n,outputs,checks,errors,latency_orig_min,latency_orig_max,real'(latency_orig_sum)/n,
            latency_bram_min,latency_bram_max,real'(latency_bram_sum)/n);
        if(errors) $fatal(1,"CONV2 BRAM EQUIVALENCE FAILED");
        done=1;
        $finish;
    end

    initial begin
        #500000000;
        if(!done) $fatal(1,"Conv2 BRAM equivalence watchdog");
    end
endmodule
