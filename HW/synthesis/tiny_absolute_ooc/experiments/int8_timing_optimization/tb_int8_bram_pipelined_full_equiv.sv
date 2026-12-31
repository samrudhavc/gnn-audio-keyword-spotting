`timescale 1ns/1ps
import graph_pkg::*;
module tb_int8_bram_pipelined_equiv #(
    parameter int LAYER=2,
    parameter int CAPACITY=64,
    parameter string WEIGHTS_PATH="conv_2_weights.mem"
);
    localparam int IN_CH=LAYER==2?8:LAYER==3?16:32;
    localparam int OUT_CH=IN_CH*2;
    localparam int ZI=LAYER==2?123:LAYER==3?147:135;
    localparam int ZW=LAYER==2?131:LAYER==3?114:119;
    localparam int ZO=LAYER==2?147:LAYER==3?135:118;
    localparam longint SCALE=LAYER==2?261778656:LAYER==3?302987200:263328320;
    localparam longint MULT=LAYER==2?62865412:LAYER==3?45890364:48936452;

    logic clk=0, reset=1;
    always #5 clk=~clk;
    event_type in_event, gold_event, pipe_event;
    edge_type [MAX_EDGES-1:0] in_edges, gold_edges, pipe_edges;
    logic [7:0] in_features[0:IN_CH-1];
    logic [7:0] gold_features[0:OUT_CH-1], pipe_features[0:OUT_CH-1];
    logic gold_ready, gold_busy, pipe_ready, pipe_busy;
    logic [31:0] event_words[0:CAPACITY-1];
    logic [356:0] edge_words[0:CAPACITY-1];
    logic [IN_CH*8-1:0] input_words[0:CAPACITY-1];
    logic [OUT_CH*8-1:0] expected[0:CAPACITY-1];
    string base, refs, path;
    integer n, errors=0, checks=0, accepted=0, gold_outputs=0, pipe_outputs=0;
    integer cycle=0, lat_gold_sum=0, lat_pipe_sum=0;
    integer issue_tokens=0, retire_tokens=0, issue_channel_next=0, retire_channel_next=0;
    integer issue_slot=-1, retire_slot=-1;
    integer last_issue_cycle=-1, issue_ii_min=1000000, issue_ii_max=0, issue_ii_sum=0, issue_ii_count=0;
    integer retire_lat_min=1000000, retire_lat_max=0, retire_lat_sum=0, retire_lat_count=0;
    integer issue_cycles_q[0:7], qwr=0, qrd=0;
    integer last_accept_cycle=-1, accept_interval_min=1000000, accept_interval_max=0, accept_interval_sum=0, accept_interval_count=0;
    integer last_pipe_done=-1, completion_interval_min=1000000, completion_interval_max=0, completion_interval_sum=0, completion_interval_count=0;
    logic prev_s1_valid=0, prev_s2_valid=0; logic [4:0] prev_s1_slot,prev_s2_slot; logic [6:0] prev_s1_channel,prev_s2_channel;
    integer lat_gold_min=1000000, lat_gold_max=0;
    integer lat_pipe_min=1000000, lat_pipe_max=0;
    bit done=0;

    convolution_tiny_int8_bram_generalized #(
        .INPUT_FEATURES(IN_CH), .OUTPUT_FEATURES(OUT_CH),
        .INPUT_ZERO(ZI), .WEIGHT_ZERO(ZW), .OUTPUT_ZERO(ZO),
        .INPUT_SCALE_Q32(SCALE), .MULTIPLIER_Q32(MULT),
        .WEIGHTS_PATH(WEIGHTS_PATH)
    ) golden (
        .clk, .reset, .in_event, .in_edges, .in_features,
        .ready(gold_ready), .busy(gold_busy), .out_event(gold_event),
        .out_edges(gold_edges), .out_features(gold_features)
    );

    convolution_tiny_int8_bram_pipelined #(
        .INPUT_FEATURES(IN_CH), .OUTPUT_FEATURES(OUT_CH),
        .INPUT_ZERO(ZI), .WEIGHT_ZERO(ZW), .OUTPUT_ZERO(ZO),
        .INPUT_SCALE_Q32(SCALE), .MULTIPLIER_Q32(MULT),
        .WEIGHTS_PATH(WEIGHTS_PATH)
    ) pipelined (
        .clk, .reset, .in_event, .in_edges, .in_features,
        .ready(pipe_ready), .busy(pipe_busy), .out_event(pipe_event),
        .out_edges(pipe_edges), .out_features(pipe_features)
    );

    always @(posedge clk) begin
        cycle <= cycle + 1;
        if (!reset) begin
            checks = checks + 1;
            if (gold_ready === gold_busy || pipe_ready === pipe_busy) begin errors = errors + 1; $display("READY_BUSY_INVARIANT cycle=%0d", cycle); end
            // Check every registered pipeline handoff against the immediately
            // preceding stage token, plus in-edge channel order.
            if (pipelined.s1_valid) begin
                issue_tokens = issue_tokens + 1; checks = checks + 1;
                if (pipelined.s1_channel != 0 && last_issue_cycle >= 0) begin
                    if (cycle-1-last_issue_cycle < issue_ii_min) issue_ii_min=cycle-1-last_issue_cycle;
                    if (cycle-1-last_issue_cycle > issue_ii_max) issue_ii_max=cycle-1-last_issue_cycle;
                    issue_ii_sum += cycle-1-last_issue_cycle; issue_ii_count++;
                end
                last_issue_cycle=cycle-1; issue_cycles_q[qwr]=cycle-1; qwr=(qwr+1)&7;
                if (pipelined.s1_channel != issue_channel_next) begin errors = errors + 1; $display("ISSUE_ORDER cycle=%0d expected=%0d got=%0d",cycle,issue_channel_next,pipelined.s1_channel); end
                if (pipelined.s1_channel == 0) issue_slot = pipelined.s1_slot;
                else if (pipelined.s1_slot != issue_slot) begin errors = errors + 1; $display("ISSUE_SLOT cycle=%0d",cycle); end
                issue_channel_next = pipelined.s1_channel == OUT_CH-1 ? 0 : issue_channel_next+1;
            end
            if (pipelined.s2_valid) begin checks = checks + 1; if (!prev_s1_valid || pipelined.s2_slot != prev_s1_slot || pipelined.s2_channel != prev_s1_channel) begin errors = errors + 1; $display("S1_S2_TAG cycle=%0d",cycle); end end
            if (pipelined.s3_valid) begin checks = checks + 1; if (!prev_s2_valid || pipelined.s3_slot != prev_s2_slot || pipelined.s3_channel != prev_s2_channel) begin errors = errors + 1; $display("S2_S3_TAG cycle=%0d",cycle); end end
            prev_s1_valid = pipelined.s1_valid; prev_s1_slot = pipelined.s1_slot; prev_s1_channel = pipelined.s1_channel;
            prev_s2_valid = pipelined.s2_valid; prev_s2_slot = pipelined.s2_slot; prev_s2_channel = pipelined.s2_channel;
            if (pipelined.s3_valid) begin
                retire_tokens = retire_tokens + 1; checks = checks + 1;
                begin : measure_retire
                    integer d; d=cycle-issue_cycles_q[qrd]; qrd=(qrd+1)&7;
                    if(d<retire_lat_min)retire_lat_min=d; if(d>retire_lat_max)retire_lat_max=d;
                    retire_lat_sum+=d; retire_lat_count++;
                end
                if (pipelined.s3_channel != retire_channel_next) begin errors = errors + 1; $display("RETIRE_ORDER cycle=%0d expected=%0d got=%0d",cycle,retire_channel_next,pipelined.s3_channel); end
                if (pipelined.s3_channel == 0) retire_slot = pipelined.s3_slot;
                else if (pipelined.s3_slot != retire_slot) begin errors = errors + 1; $display("RETIRE_SLOT cycle=%0d",cycle); end
                retire_channel_next = pipelined.s3_channel == OUT_CH-1 ? 0 : retire_channel_next+1;
            end
            if (pipelined.context_write_enable) begin checks = checks + 1; if (issue_tokens != retire_tokens || pipelined.s1_valid || pipelined.s2_valid || pipelined.s3_valid) begin errors = errors + 1; $display("EARLY_CONTEXT_WRITE cycle=%0d issue=%0d retire=%0d",cycle,issue_tokens,retire_tokens); end end
            if (pipelined.state == 4) begin checks=checks+1; if (pipelined.s1_valid || pipelined.s2_valid || pipelined.s3_valid || issue_tokens != retire_tokens) begin errors = errors + 1; $display("EARLY_EVENT_FINISH cycle=%0d",cycle); end end
        end
    end

    task automatic submit(input integer idx);
        integer start_cycle, gold_cycle, pipe_cycle;
        event_type ge, pe;
        edge_type [MAX_EDGES-1:0] gedges, pedges;
        logic [7:0] gf[0:OUT_CH-1], pf[0:OUT_CH-1];
        begin
            while (!gold_ready || !pipe_ready) @(negedge clk);
            @(negedge clk);
            in_event = event_type'(event_words[idx]);
            in_edges = edge_words[idx];
            for (int c=0; c<IN_CH; c++) in_features[c] = input_words[idx][8*c +: 8];
            start_cycle = cycle;
            if(last_accept_cycle>=0) begin
                if(start_cycle-last_accept_cycle<accept_interval_min)accept_interval_min=start_cycle-last_accept_cycle;
                if(start_cycle-last_accept_cycle>accept_interval_max)accept_interval_max=start_cycle-last_accept_cycle;
                accept_interval_sum+=start_cycle-last_accept_cycle;accept_interval_count++;
            end
            last_accept_cycle=start_cycle;
            @(negedge clk);
            in_event = '0;
            in_edges = '0;
            accepted++;

            fork
                begin
                    wait (gold_event.valid === 1'b1);
                    #1;
                    ge = gold_event; gedges = gold_edges; gold_cycle = cycle;
                    for (int c=0; c<OUT_CH; c++) gf[c] = gold_features[c];
                end
                begin
                    wait (pipe_event.valid === 1'b1);
                    #1;
                    pe = pipe_event; pedges = pipe_edges; pipe_cycle = cycle;
                    for (int c=0; c<OUT_CH; c++) pf[c] = pipe_features[c];
                end
            join

            checks += 2;
            if (ge !== pe || gedges !== pedges) begin
                errors++;
                $display("META_MISMATCH layer=%0d event=%0d", LAYER, idx);
            end
            if (ge !== event_type'(event_words[idx]) || gedges !== edge_words[idx]) begin
                errors++;
                $display("REFERENCE_METADATA layer=%0d event=%0d", LAYER, idx);
            end
            for (int c=0; c<OUT_CH; c++) begin
                checks += 2;
                if (gf[c] !== pf[c]) begin
                    errors++;
                    $display("ENGINE_MISMATCH layer=%0d event=%0d ch=%0d gold=%0d pipe=%0d", LAYER, idx, c, gf[c], pf[c]);
                end
                if (pf[c] !== expected[idx][8*c +: 8]) begin
                    errors++;
                    $display("REFERENCE_MISMATCH layer=%0d event=%0d ch=%0d ref=%0d pipe=%0d", LAYER, idx, c, expected[idx][8*c +: 8], pf[c]);
                end
            end
            gold_outputs++;
            pipe_outputs++;
            if(last_pipe_done>=0) begin
                if(pipe_cycle-last_pipe_done<completion_interval_min)completion_interval_min=pipe_cycle-last_pipe_done;
                if(pipe_cycle-last_pipe_done>completion_interval_max)completion_interval_max=pipe_cycle-last_pipe_done;
                completion_interval_sum+=pipe_cycle-last_pipe_done;completion_interval_count++;
            end
            last_pipe_done=pipe_cycle;
            if (gold_cycle-start_cycle < lat_gold_min) lat_gold_min=gold_cycle-start_cycle;
            if (gold_cycle-start_cycle > lat_gold_max) lat_gold_max=gold_cycle-start_cycle;
            if (pipe_cycle-start_cycle < lat_pipe_min) lat_pipe_min=pipe_cycle-start_cycle;
            if (pipe_cycle-start_cycle > lat_pipe_max) lat_pipe_max=pipe_cycle-start_cycle;
            lat_gold_sum += gold_cycle-start_cycle;
            lat_pipe_sum += pipe_cycle-start_cycle;
        end
    endtask

    initial begin
        if (!$value$plusargs("BASE=%s", base) || !$value$plusargs("REFS=%s", refs) ||
            !$value$plusargs("N=%d", n)) $fatal(1,"BASE, REFS, N required");
        if (LAYER < 2 || LAYER > 4 || n < 1 || n > CAPACITY) $fatal(1,"bad configuration");
        path={base,"/events.mem"}; $readmemh(path,event_words,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,edge_words,0,n-1);
        if (LAYER==2) path={base,"/integer.mem"};
        else if (LAYER==3) path={refs,"/conv2.mem"};
        else path={refs,"/conv3.mem"};
        $readmemh(path,input_words,0,n-1);
        if (LAYER==2) path={refs,"/conv2.mem"};
        else if (LAYER==3) path={refs,"/conv3.mem"};
        else path={refs,"/conv4.mem"};
        $readmemh(path,expected,0,n-1);
        in_event='0; in_edges='0;
        foreach (in_features[c]) in_features[c]='0;
        repeat (3) @(negedge clk);
        reset=0;
        for (int i=0; i<n; i++) submit(i);
        repeat (2) @(negedge clk);
        $display("PIPE_EQ layer=%0d events=%0d accepted=%0d gold_outputs=%0d pipe_outputs=%0d checks=%0d issue_tokens=%0d retire_tokens=%0d errors=%0d issue_ii=%0d/%0d/%0.2f arithmetic_latency=%0d/%0d/%0.2f accept_interval=%0d/%0d/%0.2f serialized_pipe_completion_interval=%0d/%0d/%0.2f gold_latency_min=%0d max=%0d avg=%0.2f pipe_latency_min=%0d max=%0d avg=%0.2f cycles=%0d",
            LAYER,n,accepted,gold_outputs,pipe_outputs,checks,issue_tokens,retire_tokens,errors,
            issue_ii_min,issue_ii_max,real'(issue_ii_sum)/issue_ii_count,
            retire_lat_min,retire_lat_max,real'(retire_lat_sum)/retire_lat_count,
            accept_interval_min,accept_interval_max,real'(accept_interval_sum)/accept_interval_count,
            completion_interval_min,completion_interval_max,real'(completion_interval_sum)/completion_interval_count,
            lat_gold_min,lat_gold_max,real'(lat_gold_sum)/n,
            lat_pipe_min,lat_pipe_max,real'(lat_pipe_sum)/n,cycle);
        if (accepted!=n || gold_outputs!=n || pipe_outputs!=n || issue_tokens!=retire_tokens || errors)
            $fatal(1,"pipelined INT8 equivalence failure");
        done=1;
        $finish;
    end
    initial begin
        #500000000;
        if (!done) $fatal(1,"pipelined INT8 equivalence watchdog");
    end
endmodule
