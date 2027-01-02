`timescale 1ns/1ps
module tb_tiny_mean_pool_fixture_regression;
    import graph_pkg::*;
    localparam int C=64, MAX_EVENTS=16384, MAX_SAMPLES=20;
    logic clk=0, reset=1, in_valid=0, in_last=0, out_ready=0;
    logic [7:0] in_features[0:C-1];
    logic gold_ready, pipe_ready, gold_valid, pipe_valid, gold_error, pipe_error;
    logic [7:0] gold_features[0:C-1], pipe_features[0:C-1];
    logic [31:0] event_words[0:MAX_EVENTS-1];
    logic [511:0] conv4_words[0:MAX_EVENTS-1], pooled_refs[0:MAX_SAMPLES-1];
    integer cycles=0, accepted=0, gold_completed=0, pipe_completed=0, output_handshakes=0;
    integer checks=0, errors=0, issue_tokens=0, retire_tokens=0, overlap_retirements=0;
    integer issue_count_sample=0, retire_count_sample=0;
    logic [63:0] issue_seen=0, retire_seen=0;
    integer issue_ii_min=32'h7fffffff, issue_ii_max=0, retire_ii_min=32'h7fffffff, retire_ii_max=0;
    integer last_issue_cycle=-1, last_retire_cycle=-1;
    integer gold_latency_min=32'h7fffffff, gold_latency_max=0, gold_latency_sum=0;
    integer pipe_latency_min=32'h7fffffff, pipe_latency_max=0, pipe_latency_sum=0;
    integer ready_mismatch_cycles=0, driver_interval_min=32'h7fffffff, driver_interval_max=0, driver_interval_sum=0;
    integer previous_accept_cycle=-1;
    integer current_sample=0, sample_events=0, sample_count=0, capture_fd=0;
    integer n, expected_samples, timeout;
    integer ref_sum[0:C-1], ref_count=0, final_accept_cycle=0;
    logic [511:0] gold_capture, pipe_capture;
    string dataset_name, base_dir, layer_dir, pool_dir, capture_path, path;
    always #5 clk=~clk;
    always @(posedge clk) cycles=cycles+1;

    tiny_mean_pool #(.CHANNELS(C),.MAX_EVENTS(MAX_EVENTS),.COUNT_WIDTH(15),.SUM_WIDTH(22)) gold (
        .clk,.reset,.in_valid,.in_last,.in_features,.in_ready(gold_ready),
        .out_valid(gold_valid),.out_ready,.out_error(gold_error),.out_features(gold_features)
    );
    tiny_mean_pool_pipelined #(.CHANNELS(C),.MAX_EVENTS(MAX_EVENTS),.COUNT_WIDTH(15),.SUM_WIDTH(22)) piped (
        .clk,.reset,.in_valid,.in_last,.in_features,.in_ready(pipe_ready),
        .out_valid(pipe_valid),.out_ready,.out_error(pipe_error),.out_features(pipe_features)
    );

    always @(posedge clk) begin : token_and_protocol_monitor
        integer ch, interval;
        bit take_input, take_output;
        take_input=!reset && in_valid && gold_ready && pipe_ready;
        take_output=!reset && out_ready && gold_valid && pipe_valid;
        if (!reset) begin
            checks++;
            if (gold_ready!==pipe_ready) ready_mismatch_cycles++;
            if (take_input) begin
                accepted++;
                if(previous_accept_cycle>=0) begin
                    interval=cycles-previous_accept_cycle;
                    if(interval<driver_interval_min) driver_interval_min=interval;
                    if(interval>driver_interval_max) driver_interval_max=interval;
                    driver_interval_sum+=interval;
                end
                previous_accept_cycle=cycles;
            end
            if(take_output) output_handshakes++;
            if(piped.divider_in_valid) begin
                ch=piped.issue_channel;
                issue_tokens++;
                if(ch==0) begin issue_seen=0; issue_count_sample=0; last_issue_cycle=-1; end
                if(ch>=C || issue_seen[ch]) begin errors++; $display("POOL_FIX duplicate/out-of-range issue dataset=%s sample=%0d ch=%0d",dataset_name,current_sample,ch); end
                else issue_seen[ch]=1'b1;
                issue_count_sample++;
                if(last_issue_cycle>=0) begin
                    interval=cycles-last_issue_cycle;
                    if(interval<issue_ii_min) issue_ii_min=interval;
                    if(interval>issue_ii_max) issue_ii_max=interval;
                end
                last_issue_cycle=cycles;
            end
            if(piped.divider_out_valid) begin
                ch=piped.divider_channel;
                retire_tokens++;
                if(piped.divider_in_valid) overlap_retirements++;
                if(ch==0) begin retire_seen=0; retire_count_sample=0; last_retire_cycle=-1; end
                if(ch>=C || retire_seen[ch]) begin errors++; $display("POOL_FIX duplicate/out-of-range retire dataset=%s sample=%0d ch=%0d",dataset_name,current_sample,ch); end
                else retire_seen[ch]=1'b1;
                retire_count_sample++;
                if(last_retire_cycle>=0) begin
                    interval=cycles-last_retire_cycle;
                    if(interval<retire_ii_min) retire_ii_min=interval;
                    if(interval>retire_ii_max) retire_ii_max=interval;
                end
                last_retire_cycle=cycles;
                if(ch==C-1 && retire_count_sample!=C) begin
                    errors++; $display("POOL_FIX channel 63 retired after %0d tokens",retire_count_sample);
                end
            end
        end
    end

    task automatic fail(input string where_, input integer sample_idx, input integer channel_idx);
        begin errors++; if(errors<20) $display("POOL_FIX_FAIL dataset=%s point=%s sample=%0d ch=%0d cycle=%0d",dataset_name,where_,sample_idx,channel_idx,cycles); end
    endtask

    initial begin : fixture_stimulus
        integer fd, pool_fd, sample_idx, accepted_at_edge, output_at_edge, hold_cycles;
        integer expected, q, r, rounded, event_samples;
        event_type ev;
        if(!$value$plusargs("DATASET=%s",dataset_name) || !$value$plusargs("BASE=%s",base_dir) ||
           !$value$plusargs("LAYERS=%s",layer_dir) || !$value$plusargs("POOLS=%s",pool_dir) ||
           !$value$plusargs("N=%d",n) || !$value$plusargs("S=%d",expected_samples) ||
           !$value$plusargs("CAPTURE=%s",capture_path)) $fatal(1,"POOL_FIX missing plusargs");
        if(n<1 || n>MAX_EVENTS || expected_samples<1 || expected_samples>MAX_SAMPLES) $fatal(1,"POOL_FIX invalid N/S");
        path={base_dir,"/events.mem"}; $readmemh(path,event_words,0,n-1);
        path={layer_dir,"/conv4.mem"}; $readmemh(path,conv4_words,0,n-1);
        path={pool_dir,"/pooled.mem"}; $readmemh(path,pooled_refs,0,expected_samples-1);
        event_samples=0;
        for(int i=0;i<n;i++) begin
            ev=event_type'(event_words[i]);
            if(ev.valid!==1'b1) $fatal(1,"POOL_FIX invalid Conv4 event metadata index=%0d",i);
            if(ev.is_last) event_samples++;
        end
        if(event_samples!=expected_samples) $fatal(1,"POOL_FIX event boundaries %0d != samples %0d",event_samples,expected_samples);
        capture_fd=$fopen(capture_path,"w");
        if(capture_fd==0) $fatal(1,"POOL_FIX cannot open capture %s",capture_path);
        for(int c=0;c<C;c++) begin in_features[c]=0; ref_sum[c]=0; end
        repeat(3) @(negedge clk); reset=0;

        sample_idx=0; sample_events=0; ref_count=0;
        for(int i=0;i<n;i++) begin
            ev=event_type'(event_words[i]);
            timeout=0;
            @(negedge clk);
            while(!(gold_ready && pipe_ready) && timeout<200000) begin @(negedge clk); timeout++; end
            if(timeout==200000) $fatal(1,"POOL_FIX ready watchdog event=%0d",i);
            in_valid=1; in_last=ev.is_last;
            for(int c=0;c<C;c++) in_features[c]=conv4_words[i][8*c+:8];
            @(posedge clk);
            accepted_at_edge=gold_ready && pipe_ready;
            #1;
            if(!accepted_at_edge) fail("input-handshake",sample_idx,0);
            ref_count++; sample_events++;
            for(int c=0;c<C;c++) ref_sum[c]+=conv4_words[i][8*c+:8];
            if(ev.is_last) final_accept_cycle=cycles;
            @(negedge clk); in_valid=0; in_last=0;

            if(ev.is_last) begin
                timeout=0;
                while(!gold_valid && timeout<200000) begin @(negedge clk); timeout++; end
                if(timeout==200000) $fatal(1,"POOL_FIX golden output watchdog sample=%0d",sample_idx);
                begin integer latency; latency=cycles-final_accept_cycle;
                    if(latency<gold_latency_min) gold_latency_min=latency;
                    if(latency>gold_latency_max) gold_latency_max=latency;
                    gold_latency_sum+=latency;
                    if(latency!=64) fail("gold-latency",sample_idx,0);
                end
                timeout=0;
                while(!pipe_valid && timeout<200000) begin @(negedge clk); timeout++; end
                if(timeout==200000) $fatal(1,"POOL_FIX pipeline output watchdog sample=%0d",sample_idx);
                begin integer latency; latency=cycles-final_accept_cycle;
                    if(latency<pipe_latency_min) pipe_latency_min=latency;
                    if(latency>pipe_latency_max) pipe_latency_max=latency;
                    pipe_latency_sum+=latency;
                    if(latency!=73) fail("pipeline-latency",sample_idx,0);
                end
                if(issue_count_sample!=C || retire_count_sample!=C || issue_seen!==64'hffff_ffff_ffff_ffff ||
                   retire_seen!==64'hffff_ffff_ffff_ffff) fail("channel-token-count",sample_idx,0);
                if(gold_error || pipe_error) fail("unexpected-pool-error",sample_idx,0);
                gold_capture='0; pipe_capture='0;
                for(int c=0;c<C;c++) begin
                    q=ref_sum[c]/ref_count; r=ref_sum[c]-q*ref_count; rounded=q;
                    if(2*r>ref_count || (2*r==ref_count && (q&1))) rounded=q+1;
                    expected=pooled_refs[sample_idx][8*c+:8];
                    checks+=4;
                    if(rounded!=expected) fail("integer-ref-vs-fixture",sample_idx,c);
                    if(gold_features[c]!==expected[7:0]) fail("gold-byte",sample_idx,c);
                    if(pipe_features[c]!==expected[7:0]) fail("pipeline-byte",sample_idx,c);
                    if(gold_features[c]!==pipe_features[c]) fail("gold-vs-pipeline",sample_idx,c);
                    gold_capture[8*c+:8]=gold_features[c];
                    pipe_capture[8*c+:8]=pipe_features[c];
                end
                $fwrite(capture_fd,"%0128x\n",pipe_capture);
                hold_cycles=1+((sample_idx*7)%17);
                repeat(hold_cycles) begin
                    @(negedge clk); checks+=2;
                    if(!gold_valid || !pipe_valid || gold_ready || pipe_ready) fail("valid-hold",sample_idx,0);
                    for(int c=0;c<C;c++) begin checks+=2;
                        if(gold_features[c]!==gold_capture[8*c+:8]) fail("gold-stability",sample_idx,c);
                        if(pipe_features[c]!==pipe_capture[8*c+:8]) fail("pipeline-stability",sample_idx,c);
                    end
                end
                @(negedge clk); out_ready=1;
                @(posedge clk);
                output_at_edge=gold_valid && pipe_valid && out_ready;
                #1;
                if(!output_at_edge) fail("output-handshake",sample_idx,0);
                @(negedge clk); out_ready=0;
                gold_completed++; pipe_completed++; sample_count++;
                sample_idx++; sample_events=0; ref_count=0;
                for(int c=0;c<C;c++) ref_sum[c]=0;
            end
        end
        repeat(3) @(negedge clk);
        if(accepted!=n || sample_count!=expected_samples || gold_completed!=expected_samples || pipe_completed!=expected_samples)
            fail("dataset-transaction-count",sample_idx,0);
        if(ready_mismatch_cycles!=0) fail("ready-mismatch-cycles",sample_idx,0);
        $fclose(capture_fd);
        $display("POOL_FIXTURE dataset=%s events=%0d samples=%0d accepted=%0d golden_completed=%0d pipeline_completed=%0d output_handshakes=%0d channel_tokens_issued=%0d retired=%0d overlap_retirements=%0d feature_bytes_per_reference=%0d checks=%0d errors=%0d gold_latency_min=%0d max=%0d avg=%0.2f pipe_latency_min=%0d max=%0d avg=%0.2f issue_ii_min=%0d max=%0d retire_ii_min=%0d max=%0d ready_mismatch_cycles=%0d",dataset_name,n,sample_count,accepted,gold_completed,pipe_completed,output_handshakes,issue_tokens,retire_tokens,overlap_retirements,sample_count*C,checks,errors,gold_latency_min,gold_latency_max,real'(gold_latency_sum)/sample_count,pipe_latency_min,pipe_latency_max,real'(pipe_latency_sum)/sample_count,issue_ii_min,issue_ii_max,retire_ii_min,retire_ii_max,ready_mismatch_cycles);
        if(errors) $fatal(1,"POOL_FIXTURE failure dataset=%s errors=%0d",dataset_name,errors);
        $finish;
    end
    initial begin #2000000000; $fatal(1,"POOL_FIXTURE watchdog dataset=%s",dataset_name); end
endmodule
