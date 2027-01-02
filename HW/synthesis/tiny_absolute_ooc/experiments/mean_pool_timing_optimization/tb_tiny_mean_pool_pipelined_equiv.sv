`timescale 1ns/1ps
module tb_tiny_mean_pool_pipelined_equiv;
    localparam int C=64;
    logic clk=0, reset=1, in_valid=0, in_last=0, out_ready=0;
    logic [7:0] in_features [0:C-1];
    logic gold_ready, pipe_ready, gold_valid, pipe_valid, gold_error, pipe_error;
    logic [7:0] gold_features [0:C-1], pipe_features [0:C-1];
    integer cycle_count=0, accepted_events=0, completed_vectors=0, accepted_outputs=0;
    integer reset_aborted_samples=0, issued_tokens=0, divider_retired=0, feature_retired=0;
    integer checks=0, errors=0, sample_count=0;
    integer ref_sum [0:C-1], ref_count=0, final_accept_cycle=0;
    integer gold_latency_sum=0, pipe_latency_sum=0, gold_latency_min=32'h7fffffff, pipe_latency_min=32'h7fffffff;
    integer gold_latency_max=0, pipe_latency_max=0;
    logic gold_valid_prev=0, pipe_valid_prev=0;
    logic overflow_in_valid=0, overflow_in_last=0, overflow_out_ready=0;
    logic [7:0] overflow_features [0:C-1];
    logic overflow_gold_ready, overflow_pipe_ready, overflow_gold_valid, overflow_pipe_valid;
    logic overflow_gold_error, overflow_pipe_error;
    logic [7:0] overflow_gold_features [0:C-1], overflow_pipe_features [0:C-1];
    always #5 clk=~clk;
    always @(posedge clk) cycle_count<=cycle_count+1;

    tiny_mean_pool #(.CHANNELS(C),.MAX_EVENTS(16384),.COUNT_WIDTH(15),.SUM_WIDTH(22)) gold (
        .clk,.reset,.in_valid,.in_last,.in_features,.in_ready(gold_ready),.out_valid(gold_valid),
        .out_ready,.out_error(gold_error),.out_features(gold_features)
    );
    tiny_mean_pool_pipelined #(.CHANNELS(C),.MAX_EVENTS(16384),.COUNT_WIDTH(15),.SUM_WIDTH(22)) piped (
        .clk,.reset,.in_valid,.in_last,.in_features,.in_ready(pipe_ready),.out_valid(pipe_valid),
        .out_ready,.out_error(pipe_error),.out_features(pipe_features)
    );
    tiny_mean_pool #(.CHANNELS(C),.MAX_EVENTS(4),.COUNT_WIDTH(3),.SUM_WIDTH(10)) overflow_gold (
        .clk,.reset,.in_valid(overflow_in_valid),.in_last(overflow_in_last),.in_features(overflow_features),
        .in_ready(overflow_gold_ready),.out_valid(overflow_gold_valid),.out_ready(overflow_out_ready),
        .out_error(overflow_gold_error),.out_features(overflow_gold_features)
    );
    tiny_mean_pool_pipelined #(.CHANNELS(C),.MAX_EVENTS(4),.COUNT_WIDTH(3),.SUM_WIDTH(10)) overflow_pipe (
        .clk,.reset,.in_valid(overflow_in_valid),.in_last(overflow_in_last),.in_features(overflow_features),
        .in_ready(overflow_pipe_ready),.out_valid(overflow_pipe_valid),.out_ready(overflow_out_ready),
        .out_error(overflow_pipe_error),.out_features(overflow_pipe_features)
    );

    always @(posedge clk) begin
        // Handshakes and token consumption are sampled at the active edge,
        // before the DUT's nonblocking state updates can deassert ready/valid.
        if(!reset) begin
            if (piped.divider_in_valid) issued_tokens++;
            if (piped.divider_out_valid) begin
                divider_retired++;
                feature_retired++;
            end
            if (gold_valid && out_ready) accepted_outputs++;
            if (pipe_valid && out_ready) accepted_outputs++;
        end
        #1;
        if(!reset) begin
            if (gold_valid && !gold_valid_prev) completed_vectors++;
            if (pipe_valid && !pipe_valid_prev) completed_vectors++;
        end
        gold_valid_prev=gold_valid;
        pipe_valid_prev=pipe_valid;
    end

    task automatic clear_reference;
        ref_count=0;
        for(int c=0;c<C;c++) ref_sum[c]=0;
    endtask

    task automatic send_beat(input bit last, input logic [7:0] values [0:C-1]);
        integer timeout;
        bit accepted_at_edge;
        timeout=0;
        @(negedge clk);
        while(!(gold_ready && pipe_ready) && timeout<200) begin @(negedge clk); timeout++; end
        if(timeout==200) begin errors++; $display("POOL input-ready watchdog"); $fatal(1,"ready mismatch/deadlock"); end
        checks+=2;
        if(gold_ready!==pipe_ready) begin errors++; $display("POOL ready mismatch"); end
        in_valid=1; in_last=last;
        for(int c=0;c<C;c++) in_features[c]=values[c];
        @(posedge clk);
        accepted_at_edge = gold_ready && pipe_ready;
        #2;
        if(!accepted_at_edge) begin errors++; $display("POOL event not accepted at expected edge"); end
        accepted_events++;
        ref_count++;
        for(int c=0;c<C;c++) ref_sum[c]+=values[c];
        if(last) final_accept_cycle=cycle_count;
        @(negedge clk); in_valid=0; in_last=0;
    endtask

    task automatic finish_good_sample;
        integer timeout, gold_lat, pipe_lat, expected;
        timeout=0;
        while(!gold_valid && timeout<300) begin @(negedge clk); timeout++; end
        if(timeout==300) begin errors++; $fatal(1,"gold pool output watchdog"); end
        gold_lat=cycle_count-final_accept_cycle;
        timeout=0;
        while(!pipe_valid && timeout<300) begin @(negedge clk); timeout++; end
        if(timeout==300) begin errors++; $fatal(1,"pipelined pool output watchdog"); end
        pipe_lat=cycle_count-final_accept_cycle;
        if(gold_lat<gold_latency_min) gold_latency_min=gold_lat;
        if(gold_lat>gold_latency_max) gold_latency_max=gold_lat;
        if(pipe_lat<pipe_latency_min) pipe_latency_min=pipe_lat;
        if(pipe_lat>pipe_latency_max) pipe_latency_max=pipe_lat;
        gold_latency_sum+=gold_lat; pipe_latency_sum+=pipe_lat;
        checks+=4;
        if(gold_lat!=64) begin errors++; $display("POOL original latency expected 64 got %0d",gold_lat); end
        if(pipe_lat!=73) begin errors++; $display("POOL pipelined latency expected 73 got %0d",pipe_lat); end
        if(gold_error || pipe_error) begin errors++; $display("POOL unexpected error flag"); end
        for(int c=0;c<C;c++) begin
            integer q,r,rounded;
            q=ref_sum[c]/ref_count; r=ref_sum[c]-q*ref_count;
            rounded=q;
            if(2*r>ref_count || (2*r==ref_count && (q&1))) rounded=q+1;
            expected=(rounded>255)?255:rounded;
            checks+=2;
            if(gold_features[c]!==expected[7:0]) begin errors++; if(errors<12)$display("POOL golden mismatch sample=%0d ch=%0d exp=%0d got=%0d",sample_count,c,expected,gold_features[c]); end
            if(pipe_features[c]!==expected[7:0]) begin errors++; if(errors<12)$display("POOL pipeline mismatch sample=%0d ch=%0d exp=%0d got=%0d",sample_count,c,expected,pipe_features[c]); end
        end
        // Both implementations must retain identical results while blocked.
        for(int hold=0;hold<4;hold++) begin
            @(negedge clk); checks+=3;
            if(!gold_valid || !pipe_valid || gold_ready || pipe_ready) errors++;
            for(int c=0;c<C;c++) begin checks+=2; if(gold_features[c]!==pipe_features[c]) errors++; end
        end
        @(negedge clk); out_ready=1;
        @(posedge clk); #2;
        @(negedge clk); out_ready=0;
        sample_count++;
        clear_reference();
    endtask

    task automatic reset_and_check;
        @(negedge clk); reset=1; in_valid=0; in_last=0; out_ready=0;
        @(posedge clk); #2; checks+=4;
        if(gold_valid || pipe_valid || gold_ready || pipe_ready) errors++;
        for(int c=0;c<C;c++) begin checks+=2; if(gold_features[c]!==0 || pipe_features[c]!==0) errors++; end
        @(negedge clk); reset=0;
        @(negedge clk); checks+=2;
        if(!gold_ready || !pipe_ready || gold_valid || pipe_valid) errors++;
        clear_reference();
        reset_aborted_samples++;
    endtask

    task automatic wait_both_valid;
        integer timeout;
        timeout=0;
        while(!(gold_valid && pipe_valid) && timeout<300) begin @(negedge clk); timeout++; end
        if(timeout==300) $fatal(1,"POOL held-output watchdog");
    endtask

    task automatic overflow_beat(input bit last);
        @(negedge clk);
        while(!(overflow_gold_ready && overflow_pipe_ready)) @(negedge clk);
        overflow_in_valid=1; overflow_in_last=last;
        for(int c=0;c<C;c++) overflow_features[c]=8'h00;
        @(posedge clk); #2;
        @(negedge clk); overflow_in_valid=0; overflow_in_last=0;
    endtask

    initial begin : stimulus
        logic [7:0] values [0:C-1];
        integer timeout;
        for(int c=0;c<C;c++) begin in_features[c]=0; overflow_features[c]=0; ref_sum[c]=0; end
        repeat(3) @(negedge clk); reset=0;

        // Single event with all 64 channels exercised and varied bytes.
        for(int c=0;c<C;c++) values[c]=(c*37+11)&255;
        send_beat(1,values); finish_good_sample();

        // Two-event sample: halfway ties to even and odd quotients across channels.
        for(int c=0;c<C;c++) begin
            case(c%4)
                0: values[c]=2; 1: values[c]=3; 2: values[c]=0; default: values[c]=1;
            endcase
        end
        send_beat(0,values);
        for(int c=0;c<C;c++) begin
            case(c%4)
                0: values[c]=3; 1: values[c]=4; 2: values[c]=1; default: values[c]=2;
            endcase
        end
        send_beat(1,values); finish_good_sample();

        // Four-event mixed values, including exact and non-half remainder cases.
        for(int event_no=0;event_no<4;event_no++) begin
            for(int c=0;c<C;c++) values[c]=(c*29+event_no*53+7)&255;
            send_beat(event_no==3,values);
        end
        finish_good_sample();

        // Valid all-zero sample, then maximum byte samples.
        for(int c=0;c<C;c++) values[c]=8'h00;
        for(int event_no=0;event_no<3;event_no++) send_beat(event_no==2,values);
        finish_good_sample();
        for(int c=0;c<C;c++) values[c]=8'hff;
        for(int event_no=0;event_no<3;event_no++) send_beat(event_no==2,values);
        finish_good_sample();

        // Reset during active accumulation, then prove recovery with a new sample.
        for(int c=0;c<C;c++) values[c]=(c*3)&255;
        send_beat(0,values); reset_and_check();
        for(int c=0;c<C;c++) values[c]=(255-c)&255;
        send_beat(1,values); finish_good_sample();

        // Reset while both designs are processing the final event; pipeline tokens are active.
        for(int c=0;c<C;c++) values[c]=(c*11)&255;
        send_beat(1,values);
        repeat(3) @(negedge clk);
        reset_and_check();

        // Reset after quotient results have started retiring into output-byte registers.
        for(int c=0;c<C;c++) values[c]=(c*17+9)&255;
        send_beat(1,values);
        repeat(12) @(negedge clk);
        reset_and_check();

        // Reset with a completed pooled vector held under output backpressure.
        for(int c=0;c<C;c++) values[c]=(c*41+3)&255;
        send_beat(1,values); wait_both_valid();
        reset_and_check();

        // Independent small-profile event-count overflow (4 accepted, fifth final event errors).
        for(int event_no=0;event_no<5;event_no++) overflow_beat(event_no==4);
        timeout=0;
        while(!(overflow_gold_valid && overflow_pipe_valid) && timeout<100) begin @(negedge clk); timeout++; end
        checks+=2;
        if(timeout==100 || !overflow_gold_error || !overflow_pipe_error) begin errors++; $display("POOL parameterized overflow not reported"); end
        for(int c=0;c<C;c++) begin checks+=2; if(overflow_gold_features[c]!==0 || overflow_pipe_features[c]!==0) errors++; end
        repeat(3) begin @(negedge clk); checks+=2; if(!overflow_gold_valid || !overflow_pipe_valid) errors++; end
        overflow_out_ready=1; @(posedge clk); #2; @(negedge clk); overflow_out_ready=0;

        // Exact maximum-count and maximum-sum valid sample.
        for(int c=0;c<C;c++) values[c]=8'hff;
        for(int event_no=0;event_no<16384;event_no++) send_beat(event_no==16383,values);
        finish_good_sample();

        // Full configured event-count boundary: 16,384 nonfinal beats, then 16,385th final beat.
        for(int c=0;c<C;c++) values[c]=0;
        for(int event_no=0;event_no<16384;event_no++) send_beat(0,values);
        send_beat(1,values);
        timeout=0;
        while(!(gold_valid && pipe_valid) && timeout<20) begin @(negedge clk); timeout++; end
        checks+=2;
        if(timeout==20 || !gold_error || !pipe_error) begin errors++; $display("POOL MAX_EVENTS+1 overflow not reported"); end
        for(int c=0;c<C;c++) begin checks+=2; if(gold_features[c]!==0 || pipe_features[c]!==0) errors++; end
        out_ready=1; @(posedge clk); #2; @(negedge clk); out_ready=0;

        $display("POOL_PIPELINE accepted_events=%0d completed_vectors=%0d accepted_outputs=%0d reset_aborted_samples=%0d divider_issued=%0d divider_retired=%0d feature_retired=%0d samples_compared=%0d gold_latency_min=%0d max=%0d pipeline_latency_min=%0d max=%0d additional_cycles=%0d checks=%0d errors=%0d",accepted_events,completed_vectors,accepted_outputs,reset_aborted_samples,issued_tokens,divider_retired,feature_retired,sample_count,gold_latency_min,gold_latency_max,pipe_latency_min,pipe_latency_max,pipe_latency_sum-gold_latency_sum,checks,errors);
        if(errors) $fatal(1,"POOL_PIPELINE FAIL");
        $finish;
    end
    initial begin #10000000; $fatal(1,"POOL_PIPELINE watchdog"); end
endmodule
