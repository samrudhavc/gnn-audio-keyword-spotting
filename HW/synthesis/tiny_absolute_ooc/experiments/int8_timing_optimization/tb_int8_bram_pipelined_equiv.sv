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
            checks <= checks + 1;
            if (gold_ready === gold_busy || pipe_ready === pipe_busy) begin
                errors <= errors + 1;
                $display("READY_BUSY_INVARIANT cycle=%0d", cycle);
            end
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

            checks++;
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
        $display("PIPE_EQ layer=%0d events=%0d accepted=%0d gold_outputs=%0d pipe_outputs=%0d checks=%0d errors=%0d gold_latency_min=%0d max=%0d avg=%0.2f pipe_latency_min=%0d max=%0d avg=%0.2f cycles=%0d",
            LAYER,n,accepted,gold_outputs,pipe_outputs,checks,errors,
            lat_gold_min,lat_gold_max,real'(lat_gold_sum)/n,
            lat_pipe_min,lat_pipe_max,real'(lat_pipe_sum)/n,cycle);
        if (accepted!=n || gold_outputs!=n || pipe_outputs!=n || errors)
            $fatal(1,"pipelined INT8 equivalence failure");
        done=1;
        $finish;
    end
    initial begin
        #500000000;
        if (!done) $fatal(1,"pipelined INT8 equivalence watchdog");
    end
endmodule
