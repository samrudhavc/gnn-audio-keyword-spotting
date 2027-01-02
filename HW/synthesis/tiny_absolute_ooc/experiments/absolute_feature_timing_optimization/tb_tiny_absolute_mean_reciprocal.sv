`timescale 1ns / 1ps
module tb_tiny_absolute_mean_reciprocal;
    logic clk = 0, reset = 1, in_valid = 0;
    logic [24:0] in_sum_t = 0;
    logic [13:0] in_sum_f = 0;
    logic [4:0] in_count = 0;
    logic [15:0] in_tag = 0;
    logic out_valid;
    logic [19:0] out_mean_t;
    logic [9:0] out_mean_f;
    logic [24:0] out_quotient_t;
    logic [13:0] out_quotient_f;
    logic [4:0] out_remainder_t, out_remainder_f;
    logic [15:0] out_tag;
    logic [83:0] cases [0:20000];
    logic [24:0] expected_qt [0:65535];
    logic [13:0] expected_qf [0:65535];
    logic [4:0] expected_rt [0:65535], expected_rf [0:65535];
    logic [15:0] expected_tag [0:65535];
    logic expected_retire [0:65535];
    integer accepted_cycle [0:65535];
    integer case_count, cycle_count = 0, accepted = 0, retired = 0;
    integer aborted = 0, checks = 0, errors = 0, max_inflight = 0;
    integer inflight = 0, min_issue_interval = 999999, min_retire_interval = 999999;
    integer last_issue_cycle = -1, last_retire_cycle = -1;
    integer i, stage;
    string fixture_path;
    logic [24:0] probe_sum_t;
    logic [13:0] probe_sum_f;
    logic [4:0] probe_count;
    logic [24:0] probe_qt;
    logic [13:0] probe_qf;
    logic [4:0] probe_rt, probe_rf;

    always #5 clk = ~clk;

    tiny_absolute_mean_reciprocal dut (
        .clk, .reset, .in_valid, .in_sum_t, .in_sum_f, .in_count, .in_tag,
        .out_valid, .out_mean_t, .out_mean_f, .out_quotient_t, .out_quotient_f,
        .out_remainder_t, .out_remainder_f, .out_tag
    );

    always @(posedge clk) begin
        cycle_count = cycle_count + 1;
        #1;
        if (!reset && out_valid) begin
            checks = checks + 1;
            if (!expected_retire[out_tag]) begin
                errors = errors + 1;
                $display("unexpected or aborted mean token retired tag=%0d cycle=%0d", out_tag, cycle_count);
            end else begin
                if (out_quotient_t !== expected_qt[out_tag] || out_mean_t !== expected_qt[out_tag][19:0]) begin
                    errors = errors + 1;
                    $display("timestamp quotient mismatch tag=%0d expected=%0d got=%0d", out_tag, expected_qt[out_tag], out_quotient_t);
                end
                if (out_quotient_f !== expected_qf[out_tag] || out_mean_f !== expected_qf[out_tag][9:0]) begin
                    errors = errors + 1;
                    $display("channel quotient mismatch tag=%0d expected=%0d got=%0d", out_tag, expected_qf[out_tag], out_quotient_f);
                end
                if (out_remainder_t !== expected_rt[out_tag] || out_remainder_f !== expected_rf[out_tag]) begin
                    errors = errors + 1;
                    $display("remainder mismatch tag=%0d expected=(%0d,%0d) got=(%0d,%0d)", out_tag, expected_rt[out_tag], expected_rf[out_tag], out_remainder_t, out_remainder_f);
                end
                if (out_tag !== expected_tag[out_tag]) begin
                    errors = errors + 1;
                    $display("mean tag mismatch expected=%0d got=%0d", expected_tag[out_tag], out_tag);
                end
                if (cycle_count - accepted_cycle[out_tag] != 2) begin
                    errors = errors + 1;
                    $display("mean pipeline latency tag=%0d cycles=%0d expected=2", out_tag, cycle_count - accepted_cycle[out_tag]);
                end
                retired = retired + 1;
                inflight = inflight - 1;
                if (last_retire_cycle >= 0 && cycle_count-last_retire_cycle < min_retire_interval)
                    min_retire_interval = cycle_count-last_retire_cycle;
                last_retire_cycle = cycle_count;
                expected_retire[out_tag] = 1'b0;
            end
        end
    end

    task automatic accept_token(
        input logic [24:0] st, input logic [13:0] sf,
        input logic [4:0] d, input logic [15:0] tag,
        input logic [24:0] qt, input logic [13:0] qf,
        input logic [4:0] rt, input logic [4:0] rf,
        input logic should_retire
    );
        begin
            expected_qt[tag] = qt;
            expected_qf[tag] = qf;
            expected_rt[tag] = rt;
            expected_rf[tag] = rf;
            expected_tag[tag] = tag;
            expected_retire[tag] = should_retire;
            @(negedge clk);
            in_sum_t = st; in_sum_f = sf; in_count = d; in_tag = tag; in_valid = 1;
            @(posedge clk); #1;
            accepted = accepted + 1;
            inflight = inflight + 1;
            if (inflight > max_inflight) max_inflight = inflight;
            if (last_issue_cycle >= 0 && cycle_count-last_issue_cycle < min_issue_interval)
                min_issue_interval = cycle_count-last_issue_cycle;
            last_issue_cycle = cycle_count;
            accepted_cycle[tag] = cycle_count;
        end
    endtask

    task automatic reset_at_stage(input integer target_stage, input logic [15:0] tag);
        begin
            probe_sum_t = 25'd1234567;
            probe_sum_f = 14'd4321;
            probe_count = 5'd7;
            probe_qt = (probe_sum_t + (probe_count >> 1)) / probe_count;
            probe_qf = (probe_sum_f + (probe_count >> 1)) / probe_count;
            probe_rt = (probe_sum_t + (probe_count >> 1)) % probe_count;
            probe_rf = (probe_sum_f + (probe_count >> 1)) % probe_count;
            accept_token(probe_sum_t, probe_sum_f, probe_count, tag,
                         probe_qt, probe_qf, probe_rt, probe_rf, 1'b0);
            if (target_stage == 2) begin
                wait (dut.s2_valid === 1'b1);
                #1;
            end else begin
                wait (dut.s1_valid === 1'b1);
                #1;
            end
            @(negedge clk); reset = 1;
            @(posedge clk); #1;
            aborted = aborted + 1;
            inflight = inflight - 1;
            if (dut.s1_valid || dut.s2_valid || out_valid) begin
                errors = errors + 1;
                $display("mean reset failed to clear pipeline valids at stage=%0d", target_stage);
            end
            @(negedge clk); reset = 0; in_valid = 0;
            repeat (4) begin
                @(posedge clk); #1;
                if (out_valid) begin errors=errors+1; $display("stale mean token after reset"); end
            end
            // A distinguishable recovery token must retire normally.
            accept_token(25'd777777, 14'd3333, 5'd5, tag+16'd1,
                         25'd155555, 14'd667, 5'd4, 5'd0, 1'b1);
            @(negedge clk); in_valid = 0;
            repeat (4) @(posedge clk);
        end
    endtask

    initial begin
        if (!$value$plusargs("FIXTURE=%s", fixture_path)) $fatal(1, "missing +FIXTURE");
        if (!$value$plusargs("N=%d", case_count)) $fatal(1, "missing +N");
        if (case_count > 20000) $fatal(1, "fixture too large");
        $readmemh(fixture_path, cases, 0, case_count-1);
        for (i=0; i<65536; i=i+1) begin
            expected_retire[i] = 1'b0;
            accepted_cycle[i] = 0;
        end
        for (i=0; i<case_count; i=i+1) begin
            expected_qt[i] = {5'd0, cases[i][39:20]};
            expected_qf[i] = {4'd0, cases[i][19:10]};
            expected_rt[i] = cases[i][9:5];
            expected_rf[i] = cases[i][4:0];
        end
        repeat (3) @(posedge clk);
        @(negedge clk); reset = 0;
        for (i=0; i<case_count; i=i+1) begin
            accept_token(cases[i][83:59], cases[i][58:45], cases[i][44:40], 16'(i),
                         {5'd0,cases[i][39:20]}, {4'd0,cases[i][19:10]},
                         cases[i][9:5], cases[i][4:0], 1'b1);
        end
        @(negedge clk); in_valid = 0;
        repeat (5) @(posedge clk);
        reset_at_stage(1, 16'hf101);
        reset_at_stage(2, 16'hf201);
        repeat (5) @(posedge clk);
        if (accepted != retired + aborted || inflight != 0) begin
            errors=errors+1;
            $display("mean token accounting accepted=%0d retired=%0d aborted=%0d inflight=%0d", accepted, retired, aborted, inflight);
        end
        if (retired != case_count + 2) begin errors=errors+1; $display("mean retire count expected=%0d got=%0d", case_count+2, retired); end
        if (min_issue_interval != 1 || min_retire_interval != 1) begin
            errors=errors+1;
            $display("mean II expected=1 got issue=%0d retire=%0d", min_issue_interval, min_retire_interval);
        end
        if (errors) $fatal(1, "MEAN_RECIPROCAL_FAIL errors=%0d checks=%0d", errors, checks);
        $display("MEAN_RECIPROCAL_PASS cases=%0d accepted=%0d retired=%0d reset_flushed=%0d checks=%0d errors=0 latency_edges=2 initiation_interval=1 max_inflight=%0d", case_count, accepted, retired, aborted, checks, max_inflight);
        $finish;
    end

    initial begin
        #10000000;
        $fatal(1, "mean reciprocal watchdog");
    end
endmodule
