`timescale 1ns/1ps
import graph_pkg::*;

module tb_tiny_graph_pool_absolute_bram #(
    parameter int CAPACITY=12000, SAMPLE_CAPACITY=32,
    parameter string W1="conv_1_weights.mem", W2="conv_2_weights.mem",
    parameter string W3="conv_3_weights.mem", W4="conv_4_weights.mem"
);
    logic clk=0, reset=1;
    always #5 clk=~clk;
    event_type in_event, gold_input;
    logic gold_ready, gold_busy, gold_graph_ready, gold_pool_ready, bram_ready, bram_busy;
    event_type g1,g2,g3,g4,d1,d2,d3,d4;
    edge_type [MAX_EDGES-1:0] ge4,de1,de2,de3,de4;
    logic [7:0] gf1[0:7],gf2[0:15],gf3[0:31],gf4[0:63];
    logic [7:0] df1[0:7],df2[0:15],df3[0:31],df4[0:63];
    logic gold_pool_valid, bram_pool_valid, gold_pool_error, bram_pool_error;
    logic pool_ready;
    logic [7:0] gold_pool[0:63], bram_pool[0:63];

    logic [31:0] event_words[0:CAPACITY-1];
    logic [356:0] edge_words[0:CAPACITY-1];
    logic [63:0] ref1[0:CAPACITY-1];
    logic [127:0] ref2[0:CAPACITY-1];
    logic [255:0] ref3[0:CAPACITY-1];
    logic [511:0] ref4[0:CAPACITY-1], ref_pool[0:SAMPLE_CAPACITY-1];
    integer accepted_cycle[0:CAPACITY-1];
    integer final_event[0:SAMPLE_CAPACITY-1];
    integer first_event[0:SAMPLE_CAPACITY-1],sample_start_cycle[0:SAMPLE_CAPACITY-1];

    string base_dir, layer_dir, pool_dir, path, output_path, dataset_name;
    integer output_fd=0;
    integer n, samples, cycles=0, checks=0, errors=0, edge_count=0;
    integer accepted=0, g1_count=0,g2_count=0,g3_count=0,g4_count=0;
    integer d1_count=0,d2_count=0,d3_count=0,d4_count=0;
    integer gp_count=0,dp_count=0, g_pool_seen=0,d_pool_seen=0;
    integer g_lat_sum[0:3],d_lat_sum[0:3],g_lat_min[0:3],d_lat_min[0:3],g_lat_max[0:3],d_lat_max[0:3];
    integer g_pool_lat_sum=0,d_pool_lat_sum=0,ready_mismatch_cycles=0;
    integer acceptance_interval_sum=0,acceptance_interval_min=32'h7fffffff,acceptance_interval_max=0;
    integer previous_accept_cycle=0;
    integer g_sample_lat_sum=0,d_sample_lat_sum=0;
    integer g_sample_lat_min=32'h7fffffff,d_sample_lat_min=32'h7fffffff;
    integer g_sample_lat_max=0,d_sample_lat_max=0;
    bit done=0;
    logic [511:0] g_pool_held,d_pool_held;
    always_comb begin gold_input=in_event; gold_input.valid=in_event.valid && gold_ready; end
    assign gold_ready = !reset && gold_graph_ready && gold_pool_ready;
    assign gold_busy = !gold_ready;
    tiny_graph_conv4_absolute #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) gold_graph (
        .clk(clk),.reset(reset),.in_event(gold_input),.ready(gold_graph_ready),.busy(),
        .conv1_event(g1),.conv2_event(g2),.conv3_event(g3),
        .conv1_features(gf1),.conv2_features(gf2),.conv3_features(gf3),
        .out_event(g4),.out_edges(ge4),.out_features(gf4)
    );
    tiny_mean_pool #(.CHANNELS(64),.MAX_EVENTS(16384),.COUNT_WIDTH(15),.SUM_WIDTH(22)) gold_pool_stage (
        .clk(clk),.reset(reset),.in_valid(g4.valid),.in_last(g4.is_last),.in_features(gf4),
        .in_ready(gold_pool_ready),.out_valid(gold_pool_valid),.out_ready(pool_ready),.out_error(gold_pool_error),.out_features(gold_pool)
    );
    tiny_graph_pool_absolute_bram #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4),.MAX_EVENTS(16384)) dut (
        .clk(clk),.reset(reset),.in_event(in_event),.ready(bram_ready),.busy(bram_busy),
        .conv1_event(d1),.conv2_event(d2),.conv3_event(d3),.conv4_event(d4),
        .conv1_edges(de1),.conv2_edges(de2),.conv3_edges(de3),.conv4_edges(de4),
        .conv1_features(df1),.conv2_features(df2),.conv3_features(df3),.conv4_features(df4),
        .pooled_valid(bram_pool_valid),.pooled_ready(pool_ready),.pooled_error(bram_pool_error),.pooled_features(bram_pool)
    );

    task automatic fail(input string where_, input integer idx, input integer ch);
        begin errors++; if(errors<20) $display("FAIL stage=%s index=%0d channel=%0d cycle=%0d",where_,idx,ch,cycles); end
    endtask
    task automatic record_latency(input integer stage,input bit experimental,input integer idx);
        integer l;
        begin
            l=cycles-accepted_cycle[idx];
            if(experimental) begin
                d_lat_sum[stage]+=l; if(l<d_lat_min[stage]) d_lat_min[stage]=l; if(l>d_lat_max[stage]) d_lat_max[stage]=l;
            end else begin
                g_lat_sum[stage]+=l; if(l<g_lat_min[stage]) g_lat_min[stage]=l; if(l>g_lat_max[stage]) g_lat_max[stage]=l;
            end
        end
    endtask

    always @(posedge clk) begin
        cycles=cycles+1;
        if(!reset && in_event.valid && gold_ready && bram_ready) begin
            if(accepted<CAPACITY) begin
                accepted_cycle[accepted]=cycles;
                for(int s=0;s<SAMPLE_CAPACITY;s++)
                    if(s<samples && accepted==first_event[s]) sample_start_cycle[s]=cycles;
            end
            if(accepted>0) begin
                integer interval;
                interval=cycles-previous_accept_cycle;
                acceptance_interval_sum+=interval;
                if(interval<acceptance_interval_min) acceptance_interval_min=interval;
                if(interval>acceptance_interval_max) acceptance_interval_max=interval;
            end
            previous_accept_cycle=cycles;
            accepted=accepted+1;
        end
    end

    // Transaction scoreboards are independent for each implementation and stage.
    // No output pulse is required to be cycle-aligned; ordering and references are.
    always @(negedge clk) if(!reset) begin : scoreboards
        integer idx;
        event_type expected_event;
        checks++;
        if(gold_ready !== !gold_busy) fail("gold-ready-busy",cycles,0);
        if(bram_ready !== !bram_busy) fail("bram-ready-busy",cycles,0);
        if(gold_ready !== bram_ready) ready_mismatch_cycles++;

        if(g1.valid) begin
            idx=g1_count; g1_count++;
            if(idx>=n) fail("gold-conv1-extra",idx,0); else begin
                expected_event=event_type'(event_words[idx]); checks++;
                if(g1!==expected_event) fail("gold-conv1-metadata",idx,0);
                record_latency(0,0,idx);
                for(int c=0;c<8;c++) begin checks++;
                    if(gf1[c]!==ref1[idx][8*c+:8]) fail("gold-conv1-feature",idx,c);
                end
            end
        end
        if(d1.valid) begin
            idx=d1_count; d1_count++;
            if(idx>=n) fail("bram-conv1-extra",idx,0); else begin
                expected_event=event_type'(event_words[idx]); checks+=2;
                if(d1!==expected_event) fail("bram-conv1-order",idx,0);
                if(d1!==expected_event) fail("bram-conv1-metadata",idx,0);
                if(de1!==edge_words[idx]) fail("conv1-edges",idx,0);
                record_latency(0,1,idx);
                for(int c=0;c<8;c++) begin checks++; if(df1[c]!==ref1[idx][8*c+:8]) fail("bram-conv1-feature",idx,c); end
            end
        end

        if(g2.valid) begin
            idx=g2_count; g2_count++;
            if(idx>=n) fail("gold-conv2-extra",idx,0); else begin
                expected_event=event_type'(event_words[idx]); checks++;
                if(g2!==expected_event) fail("gold-conv2-metadata",idx,0);
                record_latency(1,0,idx);
                for(int c=0;c<16;c++) begin checks++;
                    if(gf2[c]!==ref2[idx][8*c+:8]) fail("gold-conv2-feature",idx,c);
                end
            end
        end
        if(d2.valid) begin
            idx=d2_count; d2_count++;
            if(idx>=n) fail("bram-conv2-extra",idx,0); else begin
                checks+=2; if(d2!==event_type'(event_words[idx])) fail("bram-conv2-order",idx,0);
                if(d2!==event_type'(event_words[idx])) fail("bram-conv2-metadata",idx,0);
                if(de2!==edge_words[idx]) fail("conv2-edges",idx,0);
                record_latency(1,1,idx);
                for(int c=0;c<16;c++) begin checks++; if(df2[c]!==ref2[idx][8*c+:8]) fail("bram-conv2-feature",idx,c); end
            end
        end

        if(g3.valid) begin
            idx=g3_count; g3_count++;
            if(idx>=n) fail("gold-conv3-extra",idx,0); else begin
                expected_event=event_type'(event_words[idx]); checks++;
                if(g3!==expected_event) fail("gold-conv3-metadata",idx,0);
                record_latency(2,0,idx);
                for(int c=0;c<32;c++) begin checks++;
                    if(gf3[c]!==ref3[idx][8*c+:8]) fail("gold-conv3-feature",idx,c);
                end
            end
        end
        if(d3.valid) begin
            idx=d3_count; d3_count++;
            if(idx>=n) fail("bram-conv3-extra",idx,0); else begin
                checks+=2; if(d3!==event_type'(event_words[idx])) fail("bram-conv3-order",idx,0);
                if(d3!==event_type'(event_words[idx])) fail("bram-conv3-metadata",idx,0);
                if(de3!==edge_words[idx]) fail("conv3-edges",idx,0);
                record_latency(2,1,idx);
                for(int c=0;c<32;c++) begin checks++; if(df3[c]!==ref3[idx][8*c+:8]) fail("bram-conv3-feature",idx,c); end
            end
        end

        if(g4.valid) begin
            idx=g4_count; g4_count++;
            if(idx>=n) fail("gold-conv4-extra",idx,0); else begin
                expected_event=event_type'(event_words[idx]); checks+=2;
                if(g4!==expected_event) fail("gold-conv4-metadata",idx,0);
                if(ge4!==edge_words[idx]) fail("gold-conv4-edges",idx,0);
                record_latency(3,0,idx);
                for(int c=0;c<64;c++) begin checks++;
                    if(gf4[c]!==ref4[idx][8*c+:8]) fail("gold-conv4-feature",idx,c);
                end
            end
        end
        if(d4.valid) begin
            idx=d4_count; d4_count++;
            if(idx>=n) fail("bram-conv4-extra",idx,0); else begin
                checks+=2; if(d4!==event_type'(event_words[idx])) fail("bram-conv4-metadata",idx,0);
                if(de4!==edge_words[idx]) fail("bram-conv4-edges",idx,0);
                record_latency(3,1,idx);
                for(int c=0;c<64;c++) begin checks++; if(df4[c]!==ref4[idx][8*c+:8]) fail("bram-conv4-feature",idx,c); end
            end
        end

        if(gold_pool_valid && !g_pool_seen) begin
            idx=gp_count; gp_count++; g_pool_seen=1;
            if(idx>=samples) fail("gold-pool-extra",idx,0); else begin
                if(gold_pool_error) fail("gold-pool-error",idx,0);
                g_pool_held='0;
                for(int c=0;c<64;c++) begin checks++;
                    g_pool_held[8*c+:8]=gold_pool[c];
                    if(gold_pool[c]!==ref_pool[idx][8*c+:8]) fail("gold-pool-feature",idx,c);
                end
                g_pool_lat_sum+=cycles-accepted_cycle[final_event[idx]];
                begin
                    integer sample_cycles;
                    sample_cycles=cycles-sample_start_cycle[idx];
                    g_sample_lat_sum+=sample_cycles;
                    if(sample_cycles<g_sample_lat_min) g_sample_lat_min=sample_cycles;
                    if(sample_cycles>g_sample_lat_max) g_sample_lat_max=sample_cycles;
                end
            end
        end else if(gold_pool_valid && g_pool_seen) begin
            checks++; if(gold_pool_error) fail("gold-pool-held-error",gp_count-1,0);
            for(int c=0;c<64;c++) if(gold_pool[c]!==g_pool_held[8*c+:8]) fail("gold-pool-hold",gp_count-1,c);
        end
        if(!gold_pool_valid) g_pool_seen=0;

        if(bram_pool_valid && !d_pool_seen) begin
            idx=dp_count; dp_count++; d_pool_seen=1;
            if(idx>=samples) fail("bram-pool-extra",idx,0); else begin
                d_pool_held='0;
                if(bram_pool_error) fail("bram-pool-error",idx,0);
                for(int c=0;c<64;c++) begin
                    checks++; d_pool_held[8*c+:8]=bram_pool[c];
                    if(bram_pool[c]!==ref_pool[idx][8*c+:8]) fail("bram-pool-feature",idx,c);
                end
                d_pool_lat_sum+=cycles-accepted_cycle[final_event[idx]];
                begin
                    integer sample_cycles;
                    sample_cycles=cycles-sample_start_cycle[idx];
                    d_sample_lat_sum+=sample_cycles;
                    if(sample_cycles<d_sample_lat_min) d_sample_lat_min=sample_cycles;
                    if(sample_cycles>d_sample_lat_max) d_sample_lat_max=sample_cycles;
                    if(output_fd!=0) $fwrite(output_fd,"%0128x\n",d_pool_held);
                end
            end
        end else if(bram_pool_valid && d_pool_seen) begin
            for(int c=0;c<64;c++) begin checks++; if(bram_pool[c]!==d_pool_held[8*c+:8]) fail("bram-pool-hold",dp_count-1,c); end
        end
        if(!bram_pool_valid) d_pool_seen=0;
    end

    initial begin : stimulus
        integer timeout, sample_idx;
        bit previous_is_last;
        event_type e;
        if(!$value$plusargs("BASE=%s",base_dir) || !$value$plusargs("REFS=%s",layer_dir) ||
           !$value$plusargs("POOL=%s",pool_dir) || !$value$plusargs("N=%d",n) ||
           !$value$plusargs("S=%d",samples)) $fatal(1,"missing BASE/REFS/POOL/N/S plusargs");
        if(!$value$plusargs("DATASET=%s",dataset_name)) dataset_name="unnamed";
        if($value$plusargs("OUT=%s",output_path)) begin
            output_fd=$fopen(output_path,"w");
            if(output_fd==0) $fatal(1,"cannot open pooled capture output %s",output_path);
        end
        if(n<1 || n>CAPACITY || samples<1 || samples>SAMPLE_CAPACITY) $fatal(1,"fixture capacity exceeded");
        path={base_dir,"/events.mem"}; $readmemh(path,event_words,0,n-1);
        path={base_dir,"/edges.mem"}; $readmemh(path,edge_words,0,n-1);
        path={base_dir,"/integer.mem"}; $readmemh(path,ref1,0,n-1);
        path={layer_dir,"/conv2.mem"}; $readmemh(path,ref2,0,n-1);
        path={layer_dir,"/conv3.mem"}; $readmemh(path,ref3,0,n-1);
        path={layer_dir,"/conv4.mem"}; $readmemh(path,ref4,0,n-1);
        path={pool_dir,"/pooled.mem"}; $readmemh(path,ref_pool,0,samples-1);
        for(int s=0;s<4;s++) begin g_lat_sum[s]=0;d_lat_sum[s]=0;g_lat_min[s]=32'h7fffffff;d_lat_min[s]=32'h7fffffff;g_lat_max[s]=0;d_lat_max[s]=0;end
        sample_idx=0;
        sample_idx=0; previous_is_last=1'b1;
        for(int i=0;i<n;i++) begin
            e=event_type'(event_words[i]);
            for(int slot=0;slot<MAX_EDGES;slot++) if(edge_words[i][17*slot]) edge_count++;
            if(previous_is_last) first_event[sample_idx]=i;
            if(e.is_last) begin final_event[sample_idx]=i; sample_idx++; end
            previous_is_last=e.is_last;
        end
        if(sample_idx!=samples) $fatal(1,"fixture sample count mismatch %0d != %0d",sample_idx,samples);
        in_event='0; pool_ready=0;
        repeat(3) @(negedge clk); reset=0;
        for(int i=0;i<n;i++) begin
            e=event_type'(event_words[i]);
            timeout=0;
            while((!gold_ready || !bram_ready) && timeout<100000) begin @(negedge clk); timeout++; end
            if(timeout==100000) $fatal(1,"input ready watchdog event %0d",i);
            in_event=event_type'(event_words[i]);
            @(posedge clk);
            if(!(gold_ready && bram_ready)) fail("input-not-accepted",i,0);
            @(negedge clk); in_event='0;
            timeout=0;
            while((g4_count<i+1 || d4_count<i+1) && timeout<100000) begin @(negedge clk); timeout++; end
            if(timeout==100000) $fatal(1,"Conv4 output watchdog event %0d",i);
            if(e.is_last) begin
                timeout=0;
                while((!gold_pool_valid || !bram_pool_valid) && timeout<100000) begin @(negedge clk); timeout++; end
                if(timeout==100000) $fatal(1,"pool output watchdog sample %0d",sample_idx);
                repeat(3) @(negedge clk);
                pool_ready=1;
                @(posedge clk); @(negedge clk); pool_ready=0;
                timeout=0;
                while((gold_pool_valid || bram_pool_valid) && timeout<8) begin @(negedge clk); timeout++; end
                if(timeout==8) $fatal(1,"pool did not clear valid after acceptance");
            end
        end
        repeat(3) @(negedge clk);
        checks+=12;
        if(accepted!=n || g1_count!=n || g2_count!=n || g3_count!=n || g4_count!=n ||
           d1_count!=n || d2_count!=n || d3_count!=n || d4_count!=n || gp_count!=samples || dp_count!=samples)
            fail("transaction-count",accepted,0);
        if(errors) $fatal(1,"BRAM integration directed failure errors=%0d",errors);
        if(output_fd!=0) $fclose(output_fd);
        $display("BRAM_INTEGRATION dataset=%s samples=%0d events=%0d connected_edges=%0d accepted=%0d gold_c1=%0d gold_c2=%0d gold_c3=%0d gold_c4=%0d bram_c1=%0d bram_c2=%0d bram_c3=%0d bram_c4=%0d pooled_gold=%0d pooled_bram=%0d checks=%0d errors=%0d ready_mismatch_cycles=%0d",dataset_name,samples,n,edge_count,accepted,g1_count,g2_count,g3_count,g4_count,d1_count,d2_count,d3_count,d4_count,gp_count,dp_count,checks,errors,ready_mismatch_cycles);
        for(int s=0;s<4;s++) $display("STAGE=%0d latency_gold_min=%0d max=%0d avg=%0.2f latency_bram_min=%0d max=%0d avg=%0.2f",s+1,g_lat_min[s],g_lat_max[s],real'(g_lat_sum[s])/n,d_lat_min[s],d_lat_max[s],real'(d_lat_sum[s])/n);
        $display("POOL final_event_to_valid_gold_avg=%0.2f bram_avg=%0.2f sample_first_accept_to_pool_gold_min=%0d max=%0d avg=%0.2f bram_min=%0d max=%0d avg=%0.2f",real'(g_pool_lat_sum)/samples,real'(d_pool_lat_sum)/samples,g_sample_lat_min,g_sample_lat_max,real'(g_sample_lat_sum)/samples,d_sample_lat_min,d_sample_lat_max,real'(d_sample_lat_sum)/samples);
        if(accepted>1) $display("ACCEPT_INTERVAL serialized_driver_min=%0d max=%0d avg=%0.2f cycles (not a saturated throughput measurement)",acceptance_interval_min,acceptance_interval_max,real'(acceptance_interval_sum)/(accepted-1));
        $display("TOTAL_CYCLES=%0d",cycles);
        done=1; $finish;
    end
    initial begin #500000000; if(!done) $fatal(1,"BRAM integration watchdog"); end
endmodule
