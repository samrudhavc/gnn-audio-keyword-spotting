`timescale 1ns/1ps
import graph_pkg::*;

module tb_tiny_graph_pool_absolute_bram_flow_reset #(
    parameter string W1="conv_1_weights.mem", W2="conv_2_weights.mem",
    parameter string W3="conv_3_weights.mem", W4="conv_4_weights.mem"
);
    logic clk=0,reset=1;
    always #5 clk=~clk;
    event_type input_event,gold_input;
    logic gold_graph_ready,gold_pool_ready,gold_ready,gold_busy,bram_ready,bram_busy,pool_ready;
    event_type g1,g2,g3,g4,d1,d2,d3,d4;
    edge_type [MAX_EDGES-1:0] ge4,de1,de2,de3,de4;
    logic [7:0] gf1[0:7],gf2[0:15],gf3[0:31],gf4[0:63];
    logic [7:0] df1[0:7],df2[0:15],df3[0:31],df4[0:63];
    logic gpv,bpv,gpe,bpe;
    logic [7:0] gpool[0:63],bpool[0:63];
    event_type expected_final[0:7],gfinal_evt[0:7],dfinal_evt[0:7];
    edge_type [MAX_EDGES-1:0] gfinal_edges[0:7],dfinal_edges[0:7];
    logic [511:0] gfinal_feat[0:7],dfinal_feat[0:7],gpool_result[0:3],bpool_result[0:3];
    integer accepted=0,gfinal_count=0,dfinal_count=0,gpool_count=0,bpool_count=0;
    integer completed_samples=0,aborted_events=0,aborted_pool_samples=0,held_busy_cycles=0;
    integer checks=0,errors=0,cycles=0;
    bit gpool_seen=0,bpool_seen=0,done=0;
    logic [511:0] hold_g,hold_b;

    always_comb begin gold_input=input_event; gold_input.valid=input_event.valid && gold_ready; end
    assign gold_ready=!reset && gold_graph_ready && gold_pool_ready;
    assign gold_busy=!gold_ready;
    tiny_graph_conv4_absolute #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) gold_graph (
        .clk(clk),.reset(reset),.in_event(gold_input),.ready(gold_graph_ready),.busy(),
        .conv1_event(g1),.conv2_event(g2),.conv3_event(g3),.conv1_features(gf1),.conv2_features(gf2),.conv3_features(gf3),
        .out_event(g4),.out_edges(ge4),.out_features(gf4)
    );
    tiny_mean_pool #(.CHANNELS(64),.MAX_EVENTS(16384),.COUNT_WIDTH(15),.SUM_WIDTH(22)) gold_pool_stage (
        .clk(clk),.reset(reset),.in_valid(g4.valid),.in_last(g4.is_last),.in_features(gf4),.in_ready(gold_pool_ready),
        .out_valid(gpv),.out_ready(pool_ready),.out_error(gpe),.out_features(gpool)
    );
    tiny_graph_pool_absolute_bram #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) dut (
        .clk(clk),.reset(reset),.in_event(input_event),.ready(bram_ready),.busy(bram_busy),
        .conv1_event(d1),.conv2_event(d2),.conv3_event(d3),.conv4_event(d4),
        .conv1_edges(de1),.conv2_edges(de2),.conv3_edges(de3),.conv4_edges(de4),
        .conv1_features(df1),.conv2_features(df2),.conv3_features(df3),.conv4_features(df4),
        .pooled_valid(bpv),.pooled_ready(pool_ready),.pooled_error(bpe),.pooled_features(bpool)
    );

    function automatic event_type make_event(input integer time_us,input integer channel,input bit last);
        event_type e;
        begin e='0; e.t=20'(time_us); e.f=10'(channel); e.is_last=last; e.valid=1; return e; end
    endfunction

    always @(posedge clk) begin
        cycles=cycles+1;
        if(!reset && input_event.valid && gold_ready && bram_ready) accepted++;
    end
    always @(negedge clk) if(!reset) begin
        logic [511:0] packed_g,packed_b;
        checks++;
        if(gold_ready !== !gold_busy || bram_ready !== !bram_busy) begin errors++; $display("READY_BUSY mismatch cycle=%0d",cycles); end
        if(g4.valid) begin
            if(gfinal_count>=8) begin errors++; $display("extra golden Conv4 output"); end
            else begin
                gfinal_evt[gfinal_count]=g4; gfinal_edges[gfinal_count]=ge4; packed_g='0;
                for(int c=0;c<64;c++) packed_g[8*c+:8]=gf4[c];
                gfinal_feat[gfinal_count]=packed_g; gfinal_count++;
            end
        end
        if(d4.valid) begin
            if(dfinal_count>=8) begin errors++; $display("extra BRAM Conv4 output"); end
            else begin
                dfinal_evt[dfinal_count]=d4; dfinal_edges[dfinal_count]=de4; packed_b='0;
                for(int c=0;c<64;c++) packed_b[8*c+:8]=df4[c];
                dfinal_feat[dfinal_count]=packed_b; dfinal_count++;
            end
        end
        if(gpv && !gpool_seen) begin
            if(gpool_count>=4) begin errors++; $display("extra golden pool output"); end
            else begin packed_g='0; for(int c=0;c<64;c++) packed_g[8*c+:8]=gpool[c]; gpool_result[gpool_count]=packed_g; gpool_count++; end
            gpool_seen=1;
        end
        if(bpv && !bpool_seen) begin
            if(bpool_count>=4) begin errors++; $display("extra BRAM pool output"); end
            else begin packed_b='0; for(int c=0;c<64;c++) packed_b[8*c+:8]=bpool[c]; bpool_result[bpool_count]=packed_b; bpool_count++; end
            bpool_seen=1;
        end
        if(!gpv) gpool_seen=0;
        if(!bpv) bpool_seen=0;
    end

    task automatic send_one(input event_type e);
        integer timeout;
        begin
            timeout=0;
            while((!gold_ready || !bram_ready) && timeout<100000) begin @(negedge clk); timeout++; end
            if(timeout==100000) $fatal(1,"send_one ready timeout");
            input_event=e;
            @(posedge clk);
            if(!(gold_ready && bram_ready)) begin errors++; $display("event not accepted by both"); end
            @(negedge clk); input_event='0;
        end
    endtask
    task automatic send_held(input event_type e);
        integer timeout;
        begin
            input_event=e; timeout=0;
            while((!gold_ready || !bram_ready) && timeout<100000) begin @(negedge clk); held_busy_cycles++; timeout++; end
            if(timeout==100000) $fatal(1,"held-valid ready timeout");
            @(posedge clk);
            if(!(gold_ready && bram_ready)) begin errors++; $display("held event not accepted exactly at ready"); end
            @(negedge clk); input_event='0;
        end
    endtask
    task automatic wait_pool;
        integer timeout;
        begin
            timeout=0;
            while((!gpv || !bpv) && timeout<100000) begin @(negedge clk); timeout++; end
            if(timeout==100000) $fatal(1,"pool valid timeout");
            checks+=2;
            if(gpe || bpe) begin errors++; $display("pool reported error gold=%b bram=%b",gpe,bpe); end
            for(int c=0;c<64;c++) begin checks++; if(gpool[c]!==bpool[c]) begin errors++; $display("pool pair mismatch c=%0d",c); end end
        end
    endtask
    task automatic hold_and_release_pool(input bit release_result);
        begin
            hold_g='0; hold_b='0;
            for(int c=0;c<64;c++) begin hold_g[8*c+:8]=gpool[c]; hold_b[8*c+:8]=bpool[c]; end
            repeat(5) begin
                @(negedge clk); checks+=2;
                if(!gpv || !bpv || bram_ready || gold_ready || gpe || bpe) begin errors++; $display("pending pool protocol mismatch"); end
                for(int c=0;c<64;c++) begin checks++; if(gpool[c]!==hold_g[8*c+:8] || bpool[c]!==hold_b[8*c+:8]) begin errors++; $display("pool changed while held c=%0d",c); end end
            end
            if(release_result) begin
                pool_ready=1; @(posedge clk); @(negedge clk); pool_ready=0; completed_samples++;
                checks++; if(gpv || bpv) begin errors++; $display("pool valid remained after ready"); end
            end
        end
    endtask
    task automatic reset_now;
        begin
            @(negedge clk); reset=1; input_event='0; pool_ready=0;
            repeat(3) @(negedge clk); reset=0;
            repeat(2) @(negedge clk);
            checks+=2;
            if(g4.valid || d4.valid || gpv || bpv || !gold_ready || !bram_ready) begin errors++; $display("reset failed to clear outputs or restore ready"); end
        end
    endtask

    initial begin : scenario
        integer i,completed_before;
        event_type active_evt,seed_evt,held_evt,pending_evt,recovery_evt;
        input_event='0; pool_ready=0; repeat(3) @(negedge clk); reset=0;

        // Active processing reset: accepted event is intentionally aborted.
        active_evt=make_event(100000,111,1); send_one(active_evt); accepted_before_reset: begin end
        repeat(5) @(negedge clk);
        if(g4.valid || d4.valid) begin errors++; $display("active reset setup completed too quickly"); end
        aborted_events++;
        reset_now();

        // Idle reset must leave no valid pulse and permit subsequent traffic.
        repeat(2) @(negedge clk); reset_now();

        // Same-channel consecutive events and held-valid across busy test context.
        seed_evt=make_event(200000,300,0); held_evt=make_event(201000,300,1);
        send_one(seed_evt);
        completed_before=gfinal_count;
        send_held(held_evt);
        wait_pool(); hold_and_release_pool(1);
        if(gfinal_count-completed_before!=2 || dfinal_count-completed_before!=2) begin errors++; $display("held sample output count mismatch"); end

        // Hold a pooled result under backpressure, then reset before acceptance.
        pending_evt=make_event(300000,450,1); send_one(pending_evt); wait_pool(); hold_and_release_pool(0);
        aborted_pool_samples++;
        reset_now();

        // A fresh one-event sample after reset proves recovery and context isolation.
        recovery_evt=make_event(400000,20,1); send_one(recovery_evt); wait_pool(); hold_and_release_pool(1);

        checks+=8;
        if(accepted!=5 || gfinal_count!=4 || dfinal_count!=4 || completed_samples!=2 || aborted_events!=1 || aborted_pool_samples!=1)
            begin errors++; $display("counts accepted=%0d gconv4=%0d dconv4=%0d pool_completed=%0d event_aborted=%0d pool_aborted=%0d",accepted,gfinal_count,dfinal_count,completed_samples,aborted_events,aborted_pool_samples); end
        if(gpool_count!=3 || bpool_count!=3) begin errors++; $display("pool result count gold=%0d bram=%0d",gpool_count,bpool_count); end
        for(i=0;i<4;i++) begin
            checks+=3;
            if(gfinal_evt[i]!==dfinal_evt[i] || gfinal_edges[i]!==dfinal_edges[i] || gfinal_feat[i]!==dfinal_feat[i]) begin errors++; $display("final transaction mismatch idx=%0d",i); end
        end
        if(gpool_result[0]!==bpool_result[0] || gpool_result[1]!==bpool_result[1] || gpool_result[2]!==bpool_result[2]) begin errors++; $display("pooled transaction order/data mismatch"); end
        if(held_busy_cycles==0) begin errors++; $display("held-valid did not encounter busy cycles"); end
        if(errors) $fatal(1,"BRAM flow/reset failure errors=%0d",errors);
        $display("BRAM_FLOW_RESET accepted=%0d conv4_completed=%0d pool_completed=%0d event_reset_aborted=%0d pending_pool_reset_aborted=%0d held_busy_cycles=%0d checks=%0d errors=%0d",accepted,gfinal_count,completed_samples,aborted_events,aborted_pool_samples,held_busy_cycles,checks,errors);
        done=1; $finish;
    end
    initial begin #500000000; if(!done) $fatal(1,"BRAM flow/reset watchdog"); end
endmodule
