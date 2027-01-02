`timescale 1ns/1ps
module tb_tiny_mean_pool_pipelined_stress;
    localparam int C=64;
    logic clk=0, reset=1, in_valid=0, in_last=0, out_ready=0;
    logic [7:0] in_features[0:C-1];
    logic g_ready,p_ready,g_valid,p_valid,g_error,p_error;
    logic [7:0] g_features[0:C-1],p_features[0:C-1];
    logic ov_in_valid=0,ov_in_last=0,ov_out_ready=0;
    logic [7:0] ov_in_features[0:C-1],ov_g_features[0:C-1],ov_p_features[0:C-1];
    logic ov_g_ready,ov_p_ready,ov_g_valid,ov_p_valid,ov_g_error,ov_p_error;
    integer cycles=0, accepted=0, g_outputs=0, p_outputs=0, output_handshakes=0;
    integer checks=0,errors=0,abort_scenarios=0,abort_tokens=0,issued=0,retired=0;
    integer g_lat_min=32'h7fffffff,g_lat_max=0,g_lat_sum=0;
    integer p_lat_min=32'h7fffffff,p_lat_max=0,p_lat_sum=0,normal_samples=0;
    integer final_cycle=0, ref_count=0;
    integer ref_sum[0:C-1];
    integer channel0_distinct=0,channel63_distinct=0,nonuniform_samples=0;
    integer held_valid_accepts=0,held_valid_busy_cycles=0;
    logic [7:0] held_snapshot[0:C-1];
    always #5 clk=~clk;
    always @(posedge clk) cycles=cycles+1;

    tiny_mean_pool #(.CHANNELS(C),.MAX_EVENTS(16384),.COUNT_WIDTH(15),.SUM_WIDTH(22)) golden (
        .clk,.reset,.in_valid,.in_last,.in_features,.in_ready(g_ready),.out_valid(g_valid),
        .out_ready,.out_error(g_error),.out_features(g_features)
    );
    tiny_mean_pool_pipelined #(.CHANNELS(C),.MAX_EVENTS(16384),.COUNT_WIDTH(15),.SUM_WIDTH(22)) piped (
        .clk,.reset,.in_valid,.in_last,.in_features,.in_ready(p_ready),.out_valid(p_valid),
        .out_ready,.out_error(p_error),.out_features(p_features)
    );
    tiny_mean_pool #(.CHANNELS(C),.MAX_EVENTS(4),.COUNT_WIDTH(3),.SUM_WIDTH(10)) overflow_golden (
        .clk,.reset,.in_valid(ov_in_valid),.in_last(ov_in_last),.in_features(ov_in_features),
        .in_ready(ov_g_ready),.out_valid(ov_g_valid),.out_ready(ov_out_ready),.out_error(ov_g_error),.out_features(ov_g_features)
    );
    tiny_mean_pool_pipelined #(.CHANNELS(C),.MAX_EVENTS(4),.COUNT_WIDTH(3),.SUM_WIDTH(10)) overflow_piped (
        .clk,.reset,.in_valid(ov_in_valid),.in_last(ov_in_last),.in_features(ov_in_features),
        .in_ready(ov_p_ready),.out_valid(ov_p_valid),.out_ready(ov_out_ready),.out_error(ov_p_error),.out_features(ov_p_features)
    );

    always @(posedge clk) begin
        integer pending;
        if(!reset) begin
            if(in_valid && g_ready && p_ready) accepted++;
            if(out_ready && g_valid && p_valid) output_handshakes++;
            if(piped.divider_in_valid) issued++;
            if(piped.divider_out_valid) retired++;
            if(g_ready!==p_ready) begin errors++; $display("POOL_STRESS ready mismatch cycle=%0d",cycles); end
        end else begin
            pending=issued-retired-abort_tokens;
            if(pending>0) abort_tokens+=pending;
        end
        #1;
    end

    function automatic logic [7:0] value_for(input integer mode,input integer seed,input integer event_no,input integer channel);
        integer v;
        begin
            case(mode)
                0: v=0;
                1: v=255;
                2: v=((channel+event_no)&1)?8'h55:8'haa;
                3: v=(seed*19+channel*37+event_no*13+(channel*event_no)%251)&255;
                default: v=(seed*1103515245 + event_no*12345 + channel*2654435761) & 255;
            endcase
            value_for=v[7:0];
        end
    endfunction

    task automatic clear_ref;
        begin ref_count=0; for(int c=0;c<C;c++) ref_sum[c]=0; end
    endtask

    task automatic send_event(input bit last,input integer mode,input integer seed,input integer event_no);
        integer timeout;
        bit accepted_at_edge;
        begin
            timeout=0; @(negedge clk);
            while(!(g_ready&&p_ready) && timeout<1000) begin @(negedge clk); timeout++; end
            if(timeout==1000) $fatal(1,"POOL_STRESS input-ready timeout");
            in_valid=1; in_last=last;
            for(int c=0;c<C;c++) in_features[c]=value_for(mode,seed,event_no,c);
            @(posedge clk); accepted_at_edge=g_ready&&p_ready; #1;
            checks++;
            if(!accepted_at_edge) begin errors++; $display("POOL_STRESS input not accepted at edge"); end
            ref_count++;
            for(int c=0;c<C;c++) ref_sum[c]+=value_for(mode,seed,event_no,c);
            if(last) final_cycle=cycles;
            @(negedge clk); in_valid=0; in_last=0;
        end
    endtask

    task automatic wait_and_compare(input integer hold_cycles);
        integer timeout,glat,plat,q,r,expected,rounded;
        bit saw_nonuniform;
        begin
            timeout=0;
            while(!g_valid && timeout<1000) begin @(negedge clk); timeout++; end
            if(timeout==1000) $fatal(1,"POOL_STRESS golden output timeout");
            glat=cycles-final_cycle;
            timeout=0;
            while(!p_valid && timeout<1000) begin @(negedge clk); timeout++; end
            if(timeout==1000) $fatal(1,"POOL_STRESS pipelined output timeout");
            plat=cycles-final_cycle;
            g_lat_sum+=glat; p_lat_sum+=plat; normal_samples++;
            if(glat<g_lat_min) g_lat_min=glat; if(glat>g_lat_max) g_lat_max=glat;
            if(plat<p_lat_min) p_lat_min=plat; if(plat>p_lat_max) p_lat_max=plat;
            checks+=4;
            if(glat!=64 || plat!=73) begin errors++; $display("POOL_STRESS latency gold=%0d pipe=%0d",glat,plat); end
            if(g_error||p_error) begin errors++; $display("POOL_STRESS unexpected error"); end
            saw_nonuniform=0;
            for(int c=0;c<C;c++) begin
                q=ref_sum[c]/ref_count; r=ref_sum[c]-q*ref_count; rounded=q;
                if(2*r>ref_count || (2*r==ref_count && (q&1))) rounded=q+1;
                expected=rounded>255?255:rounded;
                checks+=3;
                if(g_features[c]!==expected[7:0] || p_features[c]!==expected[7:0] || g_features[c]!==p_features[c]) begin
                    errors++; if(errors<10)$display("POOL_STRESS byte mismatch ch=%0d expected=%0d gold=%0d pipe=%0d",c,expected,g_features[c],p_features[c]);
                end
                held_snapshot[c]=p_features[c];
                if(p_features[c]!=p_features[0]) saw_nonuniform=1;
            end
            if(saw_nonuniform) nonuniform_samples++;
            channel0_distinct+=g_features[0]; channel63_distinct+=g_features[63];
            repeat(hold_cycles) begin
                @(negedge clk); checks+=2;
                if(!g_valid||!p_valid||g_ready||p_ready) begin errors++; $display("POOL_STRESS output hold handshake violation"); end
                for(int c=0;c<C;c++) begin checks+=2;
                    if(g_features[c]!==p_features[c] || p_features[c]!==held_snapshot[c]) begin errors++; $display("POOL_STRESS held byte changed ch=%0d",c); end
                end
            end
            @(negedge clk); out_ready=1;
            @(posedge clk); begin bit accepted_out; accepted_out=g_valid&&p_valid&&out_ready; #1;
                checks++; if(!accepted_out) begin errors++; $display("POOL_STRESS output handshake missed"); end end
            @(negedge clk); out_ready=0;
            clear_ref();
        end
    endtask

    task automatic recovery_sample(input integer id);
        begin
            send_event(0,3,id,0);
            send_event(1,3,id,1);
            wait_and_compare(1+(id%6));
        end
    endtask

    task automatic overflow_beat(input bit last,input integer seed);
        integer timeout;
        bit accepted_at_edge;
        begin
            timeout=0; @(negedge clk);
            while(!(ov_g_ready&&ov_p_ready) && timeout<100) begin @(negedge clk); timeout++; end
            if(timeout==100) $fatal(1,"POOL_STRESS overflow ready timeout");
            ov_in_valid=1; ov_in_last=last;
            for(int c=0;c<C;c++) ov_in_features[c]=(seed+c*17)&255;
            @(posedge clk); accepted_at_edge=ov_g_ready&&ov_p_ready; #1;
            checks++; if(!accepted_at_edge) begin errors++; $display("POOL_STRESS overflow beat not accepted"); end
            @(negedge clk); ov_in_valid=0; ov_in_last=0;
        end
    endtask

    task automatic abort_after_delay(input integer delay_cycles,input integer id);
        integer pending;
        begin
            send_event(1,3,id,0);
            repeat(delay_cycles) @(negedge clk);
            pending=issued-retired-abort_tokens;
            reset=1; in_valid=0; in_last=0; out_ready=0;
            if(delay_cycles>=73 && (!g_valid||!p_valid)) begin errors++; $display("POOL_STRESS expected held output at reset delay %0d",delay_cycles); end
            @(posedge clk); #1; checks+=3;
            if(g_valid||p_valid||g_ready||p_ready) begin errors++; $display("POOL_STRESS reset did not clear interface delay=%0d",delay_cycles); end
            for(int c=0;c<C;c++) begin checks+=2; if(g_features[c]!==0||p_features[c]!==0) begin errors++; $display("POOL_STRESS stale output byte after reset ch=%0d",c); end end
            @(negedge clk); reset=0; abort_scenarios++;
            repeat(10) @(negedge clk);
            if(issued-retired-abort_tokens!=0) begin errors++; $display("POOL_STRESS stale divider tokens after reset delay=%0d",delay_cycles); end
            if(pending<0) begin errors++; $display("POOL_STRESS invalid pending token accounting"); end
            clear_ref();
            recovery_sample(id);
        end
    endtask

    initial begin : stimulus
        integer len, mode, seed, busy_before, accepted_before, previous_ready;
        for(int c=0;c<C;c++) begin in_features[c]=0; ref_sum[c]=0; end
        repeat(3) @(negedge clk); reset=0;
        // Idle reset and first post-reset sample.
        @(negedge clk); reset=1; @(posedge clk); #1; @(negedge clk); reset=0; #1;
        checks+=3; if(!g_ready||!p_ready||g_valid||p_valid) begin errors++; $display("POOL_STRESS idle-reset recovery interface g_ready=%0b p_ready=%0b g_valid=%0b p_valid=%0b",g_ready,p_ready,g_valid,p_valid); end
        recovery_sample(100);

        // Channel-distinguishing edge patterns and exact byte extremes.
        for(int mode_id=0;mode_id<4;mode_id++) begin
            mode=mode_id;
            len=(mode_id==0)?1:(mode_id+2);
            for(int e=0;e<len;e++) send_event(e==len-1,mode,mode_id+3,e);
            wait_and_compare(1+(mode_id*5));
        end
        // Deterministic randomized lengths and feature bytes, including repeated channels.
        for(int sample_id=0;sample_id<25;sample_id++) begin
            len=1+((sample_id*73+11)%97);
            for(int e=0;e<len;e++) send_event(e==len-1,3,sample_id+31,e);
            wait_and_compare(1+((sample_id*7)%17));
        end

        // Hold valid while output is blocked, then accept that input once on the next ready edge.
        send_event(1,3,400,0);
        // Wait for both vectors and validate their current sample without releasing it.
        begin integer timeout,q,r,rounded,expected;
            timeout=0; while(!(g_valid&&p_valid)&&timeout<1000) begin @(negedge clk); timeout++; end
            if(timeout==1000) $fatal(1,"POOL_STRESS held-valid setup timeout");
            for(int c=0;c<C;c++) begin
                q=ref_sum[c]/ref_count; r=ref_sum[c]-q*ref_count; rounded=q;
                if(2*r>ref_count || (2*r==ref_count && (q&1))) rounded=q+1;
                expected=rounded>255?255:rounded; checks+=2;
                if(g_features[c]!==expected[7:0]||p_features[c]!==expected[7:0]) begin errors++; $display("POOL_STRESS held setup byte ch=%0d expected=%0d gold=%0d pipe=%0d",c,expected,g_features[c],p_features[c]); end
                held_snapshot[c]=p_features[c];
            end
        end
        @(negedge clk); in_valid=1; in_last=0;
        for(int c=0;c<C;c++) in_features[c]=value_for(3,401,0,c);
        accepted_before=accepted;
        repeat(5) begin
            @(negedge clk); checks++;
            if(g_ready||p_ready) begin errors++; $display("POOL_STRESS accepted while output blocked ready=%0b/%0b",g_ready,p_ready); end
            if(accepted!=accepted_before) begin errors++; $display("POOL_STRESS held input accepted before ready count=%0d before=%0d",accepted,accepted_before); end
            for(int c=0;c<C;c++) begin checks++; if(p_features[c]!==held_snapshot[c]) begin errors++; $display("POOL_STRESS output changed while input blocked ch=%0d",c); end end
            held_valid_busy_cycles++;
        end
        @(negedge clk); out_ready=1;
        @(posedge clk); begin bit output_only; output_only=g_valid&&p_valid&&out_ready; #1;
            checks++; if(!output_only || accepted!=accepted_before) begin errors++; $display("POOL_STRESS held output handshake expected only accepted=%0d before=%0d",accepted,accepted_before); end end
        @(negedge clk); out_ready=0;
        @(posedge clk); begin bit input_accepted; input_accepted=in_valid&&g_ready&&p_ready; #1;
            checks++; if(!input_accepted || accepted!=accepted_before+1) begin errors++; $display("POOL_STRESS held input transition accepted=%0b total=%0d before=%0d",input_accepted,accepted,accepted_before); end else held_valid_accepts++; end
        ref_count=1; for(int c=0;c<C;c++) ref_sum[c]=in_features[c];
        @(negedge clk); in_valid=0;
        send_event(1,3,401,1);
        wait_and_compare(3);

        // Reset at final-event acceptance, each issue/drain phase, rounding, and held output.
        abort_after_delay(0,500);
        abort_after_delay(1,501);
        abort_after_delay(8,502);
        abort_after_delay(9,503);
        abort_after_delay(12,504);
        abort_after_delay(63,505);
        abort_after_delay(64,506);
        abort_after_delay(65,507);
        abort_after_delay(72,508);
        abort_after_delay(73,509);

        // Exercise the full Tiny bound and the maximum valid per-channel sum.
        // The last event is accepted at count 16384 and must be included.
        for(int e=0;e<16384;e++) send_event(e==16383,1,600,e);
        wait_and_compare(3);

        checks+=5;
        if(held_valid_accepts!=1 || held_valid_busy_cycles!=5) begin errors++; $display("POOL_STRESS held-valid counts accepted=%0d busy=%0d",held_valid_accepts,held_valid_busy_cycles); end
        if(normal_samples<39) begin errors++; $display("POOL_STRESS too few completed comparison samples=%0d",normal_samples); end
        if(g_lat_min!=64||g_lat_max!=64||p_lat_min!=73||p_lat_max!=73) begin errors++; $display("POOL_STRESS latency ranges gold=%0d..%0d pipe=%0d..%0d",g_lat_min,g_lat_max,p_lat_min,p_lat_max); end
        if(issued!=retired+abort_tokens) begin errors++; $display("POOL_STRESS token accounting issued=%0d retired=%0d reset_canceled=%0d",issued,retired,abort_tokens); end
        // Overflow is sticky until the final drain beat; post-overflow input is accepted but ignored.
        for(int e=0;e<4;e++) overflow_beat(0,20+e);
        overflow_beat(0,24); // fifth beat exceeds MAX_EVENTS, but is not final
        overflow_beat(0,25); // continued input remains in the overflow drain
        overflow_beat(1,26); // final beat returns error and an all-zero vector
        begin integer timeout; timeout=0;
            while(!(ov_g_valid&&ov_p_valid)&&timeout<100) begin @(negedge clk); timeout++; end
            checks+=3;
            if(timeout==100||!ov_g_error||!ov_p_error) begin errors++; $display("POOL_STRESS continued overflow flags timeout=%0d golden=%0b piped=%0b",timeout,ov_g_error,ov_p_error); end
            for(int c=0;c<C;c++) begin checks+=2; if(ov_g_features[c]!==0||ov_p_features[c]!==0) begin errors++; $display("POOL_STRESS overflow nonzero channel=%0d gold=%0d pipe=%0d",c,ov_g_features[c],ov_p_features[c]); end end
            repeat(4) begin @(negedge clk); checks+=2; if(!ov_g_valid||!ov_p_valid||!ov_g_error||!ov_p_error) begin errors++; $display("POOL_STRESS overflow hold flags gold=%0b pipe=%0b gold_error=%0b pipe_error=%0b",ov_g_valid,ov_p_valid,ov_g_error,ov_p_error); end end
        end
        @(negedge clk); ov_out_ready=1; @(posedge clk); #1; @(negedge clk); ov_out_ready=0;
        @(negedge clk); reset=1; @(posedge clk); #1; @(negedge clk); reset=0;
        overflow_beat(1,73);
        begin integer timeout; timeout=0;
            while(!(ov_g_valid&&ov_p_valid)&&timeout<100) begin @(negedge clk); timeout++; end
            checks+=2; if(timeout==100||ov_g_error||ov_p_error) begin errors++; $display("POOL_STRESS overflow reset recovery timeout=%0d errors=%0b/%0b",timeout,ov_g_error,ov_p_error); end
            for(int c=0;c<C;c++) begin checks+=2; if(ov_g_features[c]!==ov_in_features[c]||ov_p_features[c]!==ov_in_features[c]) begin errors++; $display("POOL_STRESS overflow recovery channel=%0d exp=%0d gold=%0d pipe=%0d",c,ov_in_features[c],ov_g_features[c],ov_p_features[c]); end end
        end
        ov_out_ready=1; @(posedge clk); #1; @(negedge clk); ov_out_ready=0;
        checks+=3;
        $display("POOL_STRESS samples=%0d accepted_events=%0d output_handshakes=%0d abort_scenarios=%0d tokens_issued=%0d retired=%0d reset_canceled=%0d held_valid_busy_cycles=%0d held_valid_accepts=%0d channel0_sum=%0d channel63_sum=%0d nonuniform_samples=%0d checks=%0d errors=%0d gold_latency_min=%0d max=%0d avg=%0.2f pipe_latency_min=%0d max=%0d avg=%0.2f",normal_samples,accepted,output_handshakes,abort_scenarios,issued,retired,abort_tokens,held_valid_busy_cycles,held_valid_accepts,channel0_distinct,channel63_distinct,nonuniform_samples,checks,errors,g_lat_min,g_lat_max,real'(g_lat_sum)/normal_samples,p_lat_min,p_lat_max,real'(p_lat_sum)/normal_samples);
        if(errors) $fatal(1,"POOL_STRESS failed errors=%0d",errors);
        $finish;
    end
    initial begin #200000000; $fatal(1,"POOL_STRESS watchdog"); end
endmodule
