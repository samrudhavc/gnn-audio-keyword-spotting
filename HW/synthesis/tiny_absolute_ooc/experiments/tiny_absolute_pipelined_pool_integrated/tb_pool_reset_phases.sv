`timescale 1ns/1ps
import graph_pkg::*;

module tb_pool_reset_phases #(
    parameter string W1="conv_1_weights.mem", W2="conv_2_weights.mem",
    parameter string W3="conv_3_weights.mem", W4="conv_4_weights.mem"
);
    logic clk=0, reset=1, pooled_ready=0;
    always #5 clk=~clk;
    event_type in_event;
    logic old_ready,new_ready,old_busy,new_busy,old_valid,new_valid,old_error,new_error;
    event_type o1,o2,o3,o4,n1,n2,n3,n4;
    edge_type [MAX_EDGES-1:0] oe1,oe2,oe3,oe4,ne1,ne2,ne3,ne4;
    logic [7:0] of1[0:7],of2[0:15],of3[0:31],of4[0:63];
    logic [7:0] nf1[0:7],nf2[0:15],nf3[0:31],nf4[0:63];
    logic [7:0] old_pool[0:63],new_pool[0:63];
    integer checks=0,errors=0,accepted=0,conv4_outputs=0,samples_completed=0;
    integer tokens_issued=0,tokens_retired=0,tokens_flushed=0,reset_cases=0,cycles=0;
    bit done=0;

    tiny_graph_pool_absolute_pipelined #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) golden_pool_top (
        .clk,.reset,.in_event,.ready(old_ready),.busy(old_busy),
        .conv1_event(o1),.conv2_event(o2),.conv3_event(o3),.conv4_event(o4),
        .conv1_edges(oe1),.conv2_edges(oe2),.conv3_edges(oe3),.conv4_edges(oe4),
        .conv1_features(of1),.conv2_features(of2),.conv3_features(of3),.conv4_features(of4),
        .pooled_valid(old_valid),.pooled_ready,.pooled_error(old_error),.pooled_features(old_pool));

    tiny_graph_pool_absolute_pipelined_pool #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) new_pool_top (
        .clk,.reset,.in_event,.ready(new_ready),.busy(new_busy),
        .conv1_event(n1),.conv2_event(n2),.conv3_event(n3),.conv4_event(n4),
        .conv1_edges(ne1),.conv2_edges(ne2),.conv3_edges(ne3),.conv4_edges(ne4),
        .conv1_features(nf1),.conv2_features(nf2),.conv3_features(nf3),.conv4_features(nf4),
        .pooled_valid(new_valid),.pooled_ready,.pooled_error(new_error),.pooled_features(new_pool));

    always @(posedge clk) begin
        cycles=cycles+1;
        if(!reset) begin
            if(in_event.valid && old_ready && new_ready) accepted++;
            if(o4.valid) conv4_outputs++;
            if(new_pool_top.pool_stage.divider_in_valid) tokens_issued++;
            if(new_pool_top.pool_stage.divider_out_valid) tokens_retired++;
        end
    end

    task automatic fail(input string message);
        begin errors++; if(errors<20) $display("POOL_RESET_FAIL cycle=%0d %s",cycles,message); end
    endtask
    function automatic event_type make_event(input integer t,input integer f,input bit last);
        event_type e; begin e='0; e.t=20'(t); e.f=10'(f); e.is_last=last; e.valid=1; return e; end
    endfunction

    task automatic send(input bit last,input integer tag);
        integer timeout;
        begin
            timeout=0;
            while(!(old_ready && new_ready) && timeout<100000) begin @(negedge clk); timeout++; end
            if(timeout==100000) $fatal(1,"ready timeout before send");
            in_event=make_event(700000+cycles,tag,last);
            @(posedge clk);
            if(!(old_ready && new_ready)) fail("input was not accepted by both tops");
            @(negedge clk); in_event='0;
        end
    endtask

    task automatic reset_all;
        begin
            @(negedge clk);
            if(new_pool_top.pool_stage.divider_out_valid) begin end
            for(int s=0;s<=8;s++) if(new_pool_top.pool_stage.divider.valid_pipe[s]) tokens_flushed++;
            reset=1; pooled_ready=0; in_event='0;
            repeat(3) @(negedge clk);
            reset=0;
            repeat(2) @(negedge clk);
            checks+=4;
            if(old_valid || new_valid || !old_ready || !new_ready) fail("reset did not clear output/restore ready");
            for(int s=0;s<=8;s++) if(new_pool_top.pool_stage.divider.valid_pipe[s]) fail("divider valid survived reset");
        end
    endtask

    task automatic wait_condition(input integer target);
        integer timeout; bit found;
        begin
            timeout=0; found=0;
            while(!found && timeout<100000) begin
                @(negedge clk);
                case(target)
                    0: found=(new_pool_top.pool_stage.count!=0); // accumulation
                    1: found=(new_pool_top.pool_stage.state==1); // channel ISSUE
                    2: found=(new_pool_top.pool_stage.divider.valid_pipe[4]); // active divider
                    3: found=(new_pool_top.pool_stage.state==2); // DRAIN
                    4: found=(new_pool_top.pool_stage.divider_out_valid && new_pool_top.pool_stage.divider_channel==63); // final retirement edge
                endcase
                timeout++;
            end
            if(!found) $fatal(1,"did not reach pool reset target %0d",target);
        end
    endtask

    task automatic wait_and_release_recovery(input integer tag);
        integer timeout,issue_before,retire_before;
        begin
            issue_before=tokens_issued; retire_before=tokens_retired;
            send(1'b1,tag);
            timeout=0;
            while(!(old_valid && new_valid) && timeout<100000) begin @(negedge clk); timeout++; end
            if(timeout==100000) $fatal(1,"recovery pooled-valid timeout");
            checks+=2;
            if(old_error || new_error) fail("recovery sample had an error");
            for(int c=0;c<64;c++) begin checks++; if(old_pool[c]!==new_pool[c]) fail("gold/new recovery pooled byte mismatch"); end
            checks+=2;
            if(tokens_issued-issue_before!=64 || tokens_retired-retire_before!=64)
                fail($sformatf("completed sample token counts issue=%0d retire=%0d",
                               tokens_issued-issue_before,tokens_retired-retire_before));
            repeat(5) begin
                @(negedge clk); checks++;
                if(!old_valid || !new_valid) fail("output valid dropped during hold");
                for(int c=0;c<64;c++) begin checks++; if(old_pool[c]!==new_pool[c]) fail("output changed during hold"); end
            end
            pooled_ready=1; @(posedge clk); @(negedge clk); pooled_ready=0; samples_completed++;
            checks++;
            if(old_valid || new_valid) fail("output valid remained after acceptance");
        end
    endtask

    task automatic abort_at_pool_target(input integer target);
        integer before_outputs;
        begin
            before_outputs=conv4_outputs;
            send(target==0 ? 1'b0 : 1'b1,300+target);
            wait_condition(target);
            reset_cases++;
            reset_all();
            wait_and_release_recovery(400+target);
            if(conv4_outputs-before_outputs<2) fail("aborted/recovery event did not reach Conv4");
        end
    endtask

    initial begin
        in_event='0;
        repeat(3) @(negedge clk); reset=0;
        // Pool accumulation, channel issue, live restoring-divider token,
        // drain, and final channel retirement are reset separately. There is
        // no distinct registered rounding state in the verified RTL: rounding
        // is combinational from divider output and captured in out_features.
        for(int target=0;target<5;target++) abort_at_pool_target(target);
        if(accepted!=10 || samples_completed!=5 || reset_cases!=5 || tokens_issued!=tokens_retired+tokens_flushed)
            fail($sformatf("counts accepted=%0d completed=%0d resets=%0d tokens=%0d/%0d/%0d",accepted,samples_completed,reset_cases,tokens_issued,tokens_retired,tokens_flushed));
        if(errors) $fatal(1,"pool reset phase regression errors=%0d",errors);
        $display("POOL_RESET_PHASES accepted=%0d conv4_outputs=%0d completed=%0d reset_aborted=%0d divider_issued=%0d retired=%0d flushed=%0d checks=%0d errors=%0d",
                 accepted,conv4_outputs,samples_completed,reset_cases,tokens_issued,tokens_retired,tokens_flushed,checks,errors);
        done=1; $finish;
    end
    initial begin #100000000; if(!done) $fatal(1,"pool reset phase watchdog"); end
endmodule
