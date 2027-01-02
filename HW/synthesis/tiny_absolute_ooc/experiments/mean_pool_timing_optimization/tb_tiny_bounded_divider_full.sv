`timescale 1ns/1ps
module tb_tiny_bounded_divider_full;
    localparam int SUM_W=22, COUNT_W=15, TAG_W=6, PIPE_STAGES=8;
    logic clk=0, reset=1, in_valid=0;
    logic [SUM_W-1:0] in_numerator=0;
    logic [COUNT_W-1:0] in_denominator=1;
    logic [TAG_W-1:0] in_channel=0;
    logic out_valid;
    logic [7:0] out_quotient;
    logic [COUNT_W-1:0] out_remainder, out_denominator;
    logic [TAG_W-1:0] out_channel;
    logic exp_valid[0:PIPE_STAGES];
    logic [7:0] exp_q[0:PIPE_STAGES], exp_round[0:PIPE_STAGES];
    logic [COUNT_W-1:0] exp_r[0:PIPE_STAGES], exp_den[0:PIPE_STAGES];
    logic [TAG_W-1:0] exp_tag[0:PIPE_STAGES];
    integer exp_issue_cycle[0:PIPE_STAGES];
    integer cycle=0, accepted=0, retired=0, reset_flushed=0;
    integer checks=0, errors=0, max_in_flight=0;
    integer latency_min=32'h7fffffff, latency_max=0, ii_min=32'h7fffffff, ii_max=0;
    integer previous_issue=-1, stage_reset_cases=0, multi_stage_reset_cases=0;
    integer fixture_accepted=0, fixture_records=0, consecutive_run_max=0, run_now=0;
    integer reset8_visible_cases=0;
    string cases_path;
    always #5 clk=~clk;

    tiny_bounded_divider_pipelined #(
        .SUM_WIDTH(SUM_W), .COUNT_WIDTH(COUNT_W), .CHANNELS(64), .CHANNEL_WIDTH(TAG_W)
    ) dut (
        .clk, .reset, .in_valid, .in_numerator, .in_denominator, .in_channel,
        .out_valid, .out_quotient, .out_remainder, .out_denominator, .out_channel
    );

    always @(posedge clk) begin : transaction_scoreboard
        integer pending, inflight, rounded;
        cycle=cycle+1;
        if (reset) begin
            pending=0;
            for (int k=0;k<=PIPE_STAGES;k++) begin
                if (exp_valid[k]) pending++;
                exp_valid[k]=0;
            end
            reset_flushed+=pending;
            run_now=0;
            #1;
            checks++;
            if (out_valid) begin errors++; $display("DIV_FULL stale out_valid during reset cycle=%0d",cycle); end
        end else begin
            for (int k=PIPE_STAGES;k>=1;k--) begin
                exp_valid[k]=exp_valid[k-1];
                exp_q[k]=exp_q[k-1]; exp_r[k]=exp_r[k-1]; exp_den[k]=exp_den[k-1];
                exp_tag[k]=exp_tag[k-1]; exp_round[k]=exp_round[k-1];
                exp_issue_cycle[k]=exp_issue_cycle[k-1];
            end
            exp_valid[0]=in_valid;
            if (in_valid) begin
                accepted++;
                if (previous_issue>=0) begin
                    integer interval;
                    interval=cycle-previous_issue;
                    if (interval<ii_min) ii_min=interval;
                    if (interval>ii_max) ii_max=interval;
                end
                previous_issue=cycle;
                exp_q[0]=drive_expected_q;
                exp_r[0]=drive_expected_r;
                exp_den[0]=in_denominator;
                exp_tag[0]=in_channel;
                exp_round[0]=drive_expected_round;
                exp_issue_cycle[0]=cycle;
                run_now++;
                if (run_now>consecutive_run_max) consecutive_run_max=run_now;
            end else run_now=0;

            inflight=0;
            for (int k=0;k<=PIPE_STAGES;k++) if (exp_valid[k]) inflight++;
            if (inflight>max_in_flight) max_in_flight=inflight;

            #1;
            checks++;
            if (out_valid !== exp_valid[PIPE_STAGES]) begin
                errors++; $display("DIV_FULL valid mismatch cycle=%0d expected=%0b got=%0b",cycle,exp_valid[PIPE_STAGES],out_valid);
            end
            if (exp_valid[PIPE_STAGES]) begin
                checks+=5;
                if (out_quotient!==exp_q[PIPE_STAGES]) begin errors++; $display("DIV_FULL q mismatch cycle=%0d expected=%0d got=%0d",cycle,exp_q[PIPE_STAGES],out_quotient); end
                if (out_remainder!==exp_r[PIPE_STAGES]) begin errors++; $display("DIV_FULL r mismatch cycle=%0d expected=%0d got=%0d",cycle,exp_r[PIPE_STAGES],out_remainder); end
                if (out_denominator!==exp_den[PIPE_STAGES]) begin errors++; $display("DIV_FULL denominator mismatch cycle=%0d",cycle); end
                if (out_channel!==exp_tag[PIPE_STAGES]) begin errors++; $display("DIV_FULL tag mismatch cycle=%0d expected=%0d got=%0d",cycle,exp_tag[PIPE_STAGES],out_channel); end
                rounded={1'b0,out_quotient};
                if (({1'b0,out_remainder}<<1)>{1'b0,out_denominator} ||
                    (({1'b0,out_remainder}<<1)=={1'b0,out_denominator} && out_quotient[0]))
                    rounded=rounded+1;
                if (rounded[7:0]!==exp_round[PIPE_STAGES] || rounded[8]) begin
                    errors++; $display("DIV_FULL round mismatch cycle=%0d expected=%0d got=%0d",cycle,exp_round[PIPE_STAGES],rounded);
                end
                retired++;
                if (cycle-exp_issue_cycle[PIPE_STAGES]<latency_min) latency_min=cycle-exp_issue_cycle[PIPE_STAGES];
                if (cycle-exp_issue_cycle[PIPE_STAGES]>latency_max) latency_max=cycle-exp_issue_cycle[PIPE_STAGES];
                exp_valid[PIPE_STAGES]=0;
            end
        end
    end

    logic [7:0] drive_expected_q, drive_expected_round;
    logic [COUNT_W-1:0] drive_expected_r;
    task automatic drive_token(input integer numerator, input integer denominator, input integer tag);
        integer q, r, rounded;
        begin
            q=numerator/denominator; r=numerator-q*denominator;
            rounded=q;
            if (2*r>denominator || (2*r==denominator && (q&1))) rounded=q+1;
            @(negedge clk);
            in_valid=1; in_numerator=numerator[SUM_W-1:0];
            in_denominator=denominator[COUNT_W-1:0]; in_channel=tag[TAG_W-1:0];
            drive_expected_q=q[7:0]; drive_expected_r=r[COUNT_W-1:0]; drive_expected_round=rounded[7:0];
            @(posedge clk);
            @(negedge clk); in_valid=0;
        end
    endtask

    task automatic reset_at_stage(input integer stage_no);
        begin
            drive_token((31+stage_no)*(101+stage_no)+stage_no,101+stage_no,stage_no);
            repeat(stage_no) @(posedge clk);
            @(negedge clk);
            if (stage_no==8 && out_valid) reset8_visible_cases++;
            reset=1; in_valid=0;
            @(posedge clk);
            @(negedge clk); reset=0;
            repeat(10) @(negedge clk);
            checks+=2;
            if (out_valid) begin errors++; $display("DIV_FULL stale token after stage reset stage=%0d",stage_no); end
            stage_reset_cases++;
        end
    endtask

    logic [21:0] f_num;
    logic [14:0] f_den, f_r;
    logic [5:0] f_tag;
    logic [7:0] f_q, f_round;
    integer fd, scan_result, expected_records, idx;

    initial begin : stimulus
        integer n, j;
        if (!$value$plusargs("CASES=%s",cases_path) || !$value$plusargs("TOKEN_COUNT=%d",expected_records))
            $fatal(1,"DIV_FULL missing CASES/TOKEN_COUNT plusargs");
        for (int k=0;k<=PIPE_STAGES;k++) exp_valid[k]=0;
        repeat(3) @(negedge clk); reset=0;

        // Reset with one distinguishable token occupying each quotient stage.
        for (int target_stage=1;target_stage<=8;target_stage++) begin
            reset_at_stage(target_stage);
            drive_token(7*(target_stage+1),31+target_stage,63-target_stage);
            repeat(10) @(negedge clk);
        end

        // Several distinct tokens occupy all pipeline stages at reset.
        for (j=0;j<16;j++) begin
            @(negedge clk);
            in_valid=1; in_numerator=(j+1)*(37+j); in_denominator=37+j; in_channel=63-j;
            drive_expected_q=j+1; drive_expected_r=0; drive_expected_round=j+1;
            @(posedge clk);
        end
        @(negedge clk); in_valid=0; reset=1;
        @(posedge clk);
        @(negedge clk); reset=0; multi_stage_reset_cases++;
        repeat(10) @(negedge clk);
        drive_token(255*16384,16384,63);
        repeat(10) @(negedge clk);

        fd=$fopen(cases_path,"r");
        if(fd==0) $fatal(1,"DIV_FULL cannot open fixture %s",cases_path);
        for(idx=0;idx<expected_records;idx++) begin
            scan_result=$fscanf(fd,"%h %h %h %h %h %h",f_num,f_den,f_tag,f_q,f_r,f_round);
            if(scan_result!=6) $fatal(1,"DIV_FULL malformed fixture row %0d scan=%0d",idx,scan_result);
            if(f_den==0 || f_num>255*f_den || f_q>255 || f_r>=f_den || f_round>255)
                $fatal(1,"DIV_FULL invalid generated bounded fixture row=%0d",idx);
            @(negedge clk);
            in_valid=1; in_numerator=f_num; in_denominator=f_den; in_channel=f_tag;
            drive_expected_q=f_q; drive_expected_r=f_r; drive_expected_round=f_round;
            @(posedge clk);
            fixture_accepted++;
            if ((idx%257)==256) begin
                @(negedge clk); in_valid=0;
                repeat(2) @(negedge clk);
            end
            if ((idx%100000)==99999) $display("DIV_FULL progress fixture_tokens=%0d/%0d",idx+1,expected_records);
        end
        fixture_records=idx;
        $fclose(fd);
        @(negedge clk); in_valid=0;
        repeat(12) @(negedge clk);
        checks+=5;
        if(fixture_accepted!=expected_records) begin errors++; $display("DIV_FULL fixture count expected=%0d accepted=%0d",expected_records,fixture_accepted); end
        if(accepted!=retired+reset_flushed) begin errors++; $display("DIV_FULL accounting accepted=%0d retired=%0d reset_flushed=%0d",accepted,retired,reset_flushed); end
        if(latency_min!=8 || latency_max!=8) begin errors++; $display("DIV_FULL latency expected=8 got min=%0d max=%0d",latency_min,latency_max); end
        if(ii_min!=1 || ii_max<1) begin errors++; $display("DIV_FULL initiation interval invalid min=%0d max=%0d",ii_min,ii_max); end
        if(max_in_flight!=9) begin errors++; $display("DIV_FULL max in-flight expected=9 got=%0d",max_in_flight); end
        if(stage_reset_cases!=8 || multi_stage_reset_cases!=1 || reset8_visible_cases!=1) begin
            errors++; $display("DIV_FULL reset coverage stage=%0d multi=%0d stage8_visible=%0d",stage_reset_cases,multi_stage_reset_cases,reset8_visible_cases);
        end
        $display("DIV_FULL fixture_records=%0d fixture_accepted=%0d accepted_total=%0d retired=%0d reset_flushed=%0d latency_min=%0d max=%0d ii_min=%0d max=%0d max_in_flight=%0d max_continuous_run=%0d stage_reset_cases=%0d multi_stage_reset_cases=%0d checks=%0d errors=%0d",fixture_records,fixture_accepted,accepted,retired,reset_flushed,latency_min,latency_max,ii_min,ii_max,max_in_flight,consecutive_run_max,stage_reset_cases,multi_stage_reset_cases,checks,errors);
        if(errors) $fatal(1,"DIV_FULL failed errors=%0d",errors);
        $finish;
    end
    initial begin #200000000; $fatal(1,"DIV_FULL watchdog"); end
endmodule
