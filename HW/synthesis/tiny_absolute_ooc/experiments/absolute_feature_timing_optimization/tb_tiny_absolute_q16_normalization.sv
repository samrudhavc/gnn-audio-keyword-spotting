`timescale 1ns / 1ps
module tb_tiny_absolute_q16_normalization;
    logic clk = 0, reset = 1, in_valid = 0;
    logic [19:0] in_mean_t = 0;
    logic [9:0] in_mean_f = 0;
    logic [15:0] in_tag = 0;
    logic out_valid;
    logic [15:0] out_feature_t, out_feature_f, out_tag;
    logic [16:0] out_floor_q_t, out_floor_q_f;
    logic [19:0] out_remainder_t;
    logic [9:0] out_remainder_f;
    logic [125:0] cases [0:5000];
    logic [16:0] expected_qt [0:65535], expected_qf [0:65535];
    logic [19:0] expected_rt [0:65535];
    logic [9:0] expected_rf [0:65535];
    logic [15:0] expected_ot [0:65535], expected_of [0:65535];
    logic expected_retire [0:65535];
    integer accepted_cycle [0:65535];
    integer case_count, cycle_count=0, accepted=0, retired=0, aborted=0;
    integer checks=0, errors=0, inflight=0, max_inflight=0;
    integer min_issue_interval=999999, min_retire_interval=999999;
    integer last_issue_cycle=-1, last_retire_cycle=-1;
    integer i;
    string fixture_path;

    always #5 clk = ~clk;

    tiny_absolute_q16_normalization dut (
        .clk, .reset, .in_valid, .in_mean_t, .in_mean_f, .in_tag,
        .out_valid, .out_feature_t, .out_feature_f,
        .out_floor_q_t, .out_floor_q_f, .out_remainder_t, .out_remainder_f, .out_tag
    );

    always @(posedge clk) begin
        cycle_count = cycle_count + 1;
        #1;
        if (!reset && out_valid) begin
            checks = checks + 1;
            if (!expected_retire[out_tag]) begin
                errors=errors+1;
                $display("unexpected or aborted normalization token tag=%0d", out_tag);
            end else begin
                if (out_floor_q_t !== expected_qt[out_tag] || out_remainder_t !== expected_rt[out_tag]) begin
                    errors=errors+1;
                    $display("timestamp floor/remainder mismatch tag=%0d exp=(%0d,%0d) got=(%0d,%0d)", out_tag, expected_qt[out_tag], expected_rt[out_tag], out_floor_q_t, out_remainder_t);
                end
                if (out_floor_q_f !== expected_qf[out_tag] || out_remainder_f !== expected_rf[out_tag]) begin
                    errors=errors+1;
                    $display("channel floor/remainder mismatch tag=%0d exp=(%0d,%0d) got=(%0d,%0d)", out_tag, expected_qf[out_tag], expected_rf[out_tag], out_floor_q_f, out_remainder_f);
                end
                if (out_feature_t !== expected_ot[out_tag] || out_feature_f !== expected_of[out_tag]) begin
                    errors=errors+1;
                    $display("normalized bytes mismatch tag=%0d exp=(%0d,%0d) got=(%0d,%0d)", out_tag, expected_ot[out_tag], expected_of[out_tag], out_feature_t, out_feature_f);
                end
                if (cycle_count-accepted_cycle[out_tag] != 2) begin
                    errors=errors+1;
                    $display("normalization latency tag=%0d cycles=%0d expected=2", out_tag, cycle_count-accepted_cycle[out_tag]);
                end
                retired=retired+1; inflight=inflight-1;
                if (last_retire_cycle>=0 && cycle_count-last_retire_cycle<min_retire_interval)
                    min_retire_interval=cycle_count-last_retire_cycle;
                last_retire_cycle=cycle_count;
                expected_retire[out_tag]=1'b0;
            end
        end
    end

    task automatic accept_token(input logic [19:0] mt, input logic [9:0] mf,
                                input logic [15:0] tag,
                                input logic [16:0] qt, input logic [19:0] rt,
                                input logic [16:0] qf, input logic [9:0] rf,
                                input logic [15:0] ot, input logic [15:0] of,
                                input logic should_retire);
        begin
            expected_qt[tag]=qt; expected_rt[tag]=rt;
            expected_qf[tag]=qf; expected_rf[tag]=rf;
            expected_ot[tag]=ot; expected_of[tag]=of;
            expected_retire[tag]=should_retire;
            @(negedge clk);
            in_mean_t=mt; in_mean_f=mf; in_tag=tag; in_valid=1;
            @(posedge clk); #1;
            accepted=accepted+1; inflight=inflight+1;
            if (inflight>max_inflight) max_inflight=inflight;
            if (last_issue_cycle>=0 && cycle_count-last_issue_cycle<min_issue_interval)
                min_issue_interval=cycle_count-last_issue_cycle;
            last_issue_cycle=cycle_count;
            accepted_cycle[tag]=cycle_count;
        end
    endtask

    task automatic reset_at_stage(input integer target_stage, input logic [15:0] tag);
        begin
            accept_token(20'd731239, 10'd811, tag, 17'd47919, 20'd100000,
                         17'd75911, 10'd100, 16'd47919, 16'd65535, 1'b0);
            if (target_stage==2) begin wait(dut.s2_valid===1'b1); #1; end
            else begin wait(dut.s1_valid===1'b1); #1; end
            @(negedge clk); reset=1;
            @(posedge clk); #1;
            aborted=aborted+1; inflight=inflight-1;
            if (dut.s1_valid || dut.s2_valid || out_valid) begin
                errors=errors+1; $display("normalization reset failed to clear valid stages");
            end
            @(negedge clk); reset=0; in_valid=0;
            repeat(4) begin @(posedge clk); #1; if(out_valid) begin errors=errors+1; $display("stale normalization output after reset"); end end
            accept_token(20'd123456, 10'd789, tag+16'd1,
                         17'd8090, 20'd688960, 17'd73867, 10'd215,
                         16'd8091, 16'hffff, 1'b1);
            @(negedge clk); in_valid=0;
            repeat(4) @(posedge clk);
        end
    endtask

    initial begin
        if (!$value$plusargs("FIXTURE=%s", fixture_path)) $fatal(1, "missing +FIXTURE");
        if (!$value$plusargs("N=%d", case_count)) $fatal(1, "missing +N");
        if (case_count>5000) $fatal(1, "normalization fixture too large");
        $readmemh(fixture_path, cases, 0, case_count-1);
        for (i=0;i<65536;i=i+1) begin expected_retire[i]=0; accepted_cycle[i]=0; end
        for (i=0;i<case_count;i=i+1) begin
            expected_qt[i]=cases[i][95:79]; expected_rt[i]=cases[i][78:59];
            expected_qf[i]=cases[i][58:42]; expected_rf[i]=cases[i][41:32];
            expected_ot[i]=cases[i][31:16]; expected_of[i]=cases[i][15:0];
        end
        repeat(3) @(posedge clk);
        @(negedge clk); reset=0;
        for(i=0;i<case_count;i=i+1)
            accept_token(cases[i][125:106], cases[i][105:96], 16'(i),
                         cases[i][95:79], cases[i][78:59], cases[i][58:42],
                         cases[i][41:32], cases[i][31:16], cases[i][15:0], 1'b1);
        @(negedge clk); in_valid=0;
        repeat(5) @(posedge clk);
        reset_at_stage(1,16'hf301);
        reset_at_stage(2,16'hf401);
        repeat(5) @(posedge clk);
        if(accepted!=retired+aborted || inflight!=0) begin errors=errors+1; $display("normalization accounting accepted=%0d retired=%0d aborted=%0d inflight=%0d",accepted,retired,aborted,inflight); end
        if(retired!=case_count+2 || aborted!=2) begin errors=errors+1; $display("normalization retire/abort count mismatch"); end
        if(min_issue_interval!=1 || min_retire_interval!=1) begin errors=errors+1; $display("normalization II mismatch issue=%0d retire=%0d",min_issue_interval,min_retire_interval); end
        if(errors) $fatal(1,"Q16_NORMALIZATION_FAIL errors=%0d checks=%0d",errors,checks);
        $display("Q16_NORMALIZATION_PASS cases=%0d accepted=%0d retired=%0d reset_flushed=%0d checks=%0d errors=0 latency_edges=2 initiation_interval=1",case_count,accepted,retired,aborted,checks);
        $finish;
    end
    initial begin #1000000; $fatal(1,"normalization watchdog"); end
endmodule
