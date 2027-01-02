`timescale 1ns/1ps
module tb_phase3c3_mean_full;
    localparam integer MAX_ROWS = 101029;
    logic clk=0, reset=1, in_valid=0;
    logic [24:0] in_sum_t=0;
    logic [13:0] in_sum_f=0;
    logic [4:0] in_count=0;
    logic [15:0] in_tag=0;
    logic out_valid;
    logic [19:0] out_mean_t;
    logic [9:0] out_mean_f;
    logic [24:0] out_quotient_t;
    logic [13:0] out_quotient_f;
    logic [4:0] out_remainder_t, out_remainder_f;
    logic [15:0] out_tag;
    logic [83:0] cases [0:MAX_ROWS-1];
    integer case_count, sent=0, accepted=0, retired=0, inflight=0;
    integer cycle_count=0, start_cycle=-1, errors=0, output_records=0;
    integer signal_checks=0, internal_checks=0, latency_bad=0;
    integer min_issue_ii=999999, min_retire_ii=999999;
    integer last_issue=-1, last_retire=-1;
    integer accepted_cycle [0:MAX_ROWS-1];
    integer idx, i;
    string fixture_path;
    logic [24:0] ref_xt, ref_qt, ref_res_t;
    logic [13:0] ref_xf, ref_qf, ref_res_f;
    logic [24:0] ref_q0t;
    logic [13:0] ref_q0f;
    logic [63:0] recip_t, recip_f, prod_t, prod_f;

    always #5 clk=~clk;
    tiny_absolute_mean_reciprocal dut (
        .clk,.reset,.in_valid,.in_sum_t,.in_sum_f,.in_count,.in_tag,
        .out_valid,.out_mean_t,.out_mean_f,.out_quotient_t,.out_quotient_f,
        .out_remainder_t,.out_remainder_f,.out_tag
    );

    always @(negedge clk) begin
        if (reset || sent>=case_count) begin in_valid=0; end
        else begin
            in_sum_t=cases[sent][83:59];
            in_sum_f=cases[sent][58:45];
            in_count=cases[sent][44:40];
            in_tag=16'(sent);
            in_valid=1;
            sent=sent+1;
        end
    end

    always @(posedge clk) begin
        cycle_count=cycle_count+1;
        if (!reset && in_valid) begin
            if (accepted>=case_count) begin errors=errors+1; $display("mean extra input acceptance"); end
            else begin
                accepted_cycle[accepted]=cycle_count;
                if (accepted==0) start_cycle=cycle_count;
                if (last_issue>=0 && cycle_count-last_issue<min_issue_ii) min_issue_ii=cycle_count-last_issue;
                last_issue=cycle_count;
                accepted=accepted+1;
                inflight=inflight+1;
            end
        end
        // Inspect the actual reciprocal estimate/residual at the stage where
        // they are stable. The reference reciprocal is calculated independently
        // with testbench integer division, not copied from the RTL table.
        if (!reset && dut.s2_valid && retired<case_count) begin
            idx=retired;
            if (dut.s2_tag !== 16'(idx)) begin errors=errors+1; $display("mean stage tag/order mismatch idx=%0d tag=%0d",idx,dut.s2_tag); end
            if (cases[idx][44:40]>1) begin
                ref_xt=cases[idx][83:59]+(cases[idx][44:40]>>1);
                ref_xf=cases[idx][58:45]+(cases[idx][44:40]>>1);
                recip_t=64'd33554432/cases[idx][44:40];
                recip_f=64'd16384/cases[idx][44:40];
                prod_t=64'(ref_xt)*recip_t;
                prod_f=64'(ref_xf)*recip_f;
                ref_q0t=prod_t>>25; ref_q0f=prod_f>>14;
                ref_res_t=ref_xt-ref_q0t*cases[idx][44:40];
                ref_res_f=ref_xf-ref_q0f*cases[idx][44:40];
                if (dut.q0_t !== ref_q0t || dut.q0_f !== ref_q0f) begin
                    errors=errors+1; $display("mean q0 mismatch idx=%0d",idx);
                end
                if (dut.residual_t_wide !== ref_res_t || dut.residual_f_wide !== ref_res_f) begin
                    errors=errors+1; $display("mean raw residual mismatch idx=%0d",idx);
                end
                ref_qt=ref_q0t+(ref_res_t>=cases[idx][44:40]);
                ref_qf=ref_q0f+(ref_res_f>=cases[idx][44:40]);
                ref_res_t=ref_res_t-(ref_res_t>=cases[idx][44:40] ? cases[idx][44:40] : 0);
                ref_res_f=ref_res_f-(ref_res_f>=cases[idx][44:40] ? cases[idx][44:40] : 0);
                if (dut.q_t_corrected !== ref_qt || dut.q_f_corrected !== ref_qf) begin
                    errors=errors+1; $display("mean corrected quotient mismatch idx=%0d",idx);
                end
                if (dut.residual_t_corrected !== ref_res_t || dut.residual_f_corrected !== ref_res_f) begin
                    errors=errors+1; $display("mean corrected remainder mismatch idx=%0d",idx);
                end
                internal_checks=internal_checks+8;
            end
        end
        #1;
        if (!reset && out_valid) begin
            output_records=output_records+1;
            idx=retired;
            if (idx>=case_count) begin
                errors=errors+1; $display("mean extra output tag=%0d",out_tag);
            end else begin
                if (out_tag !== 16'(idx)) begin errors=errors+1; $display("mean output tag/order idx=%0d tag=%0d",idx,out_tag); end
                if (out_quotient_t !== {5'd0,cases[idx][39:20]} || out_mean_t !== cases[idx][39:20]) begin errors=errors+1; $display("mean timestamp quotient mismatch idx=%0d",idx); end
                if (out_quotient_f !== {4'd0,cases[idx][19:10]} || out_mean_f !== cases[idx][19:10]) begin errors=errors+1; $display("mean channel quotient mismatch idx=%0d",idx); end
                if (out_remainder_t !== cases[idx][9:5] || out_remainder_f !== cases[idx][4:0]) begin errors=errors+1; $display("mean remainder mismatch idx=%0d",idx); end
                if (cycle_count-accepted_cycle[idx] != 2) begin latency_bad=latency_bad+1; errors=errors+1; end
                signal_checks=signal_checks+8;
                if (last_retire>=0 && cycle_count-last_retire<min_retire_ii) min_retire_ii=cycle_count-last_retire;
                last_retire=cycle_count;
                retired=retired+1;
                inflight=inflight-1;
            end
        end
    end

    initial begin
        if (!$value$plusargs("FIXTURE=%s",fixture_path)) $fatal(1,"missing +FIXTURE");
        if (!$value$plusargs("N=%d",case_count)) $fatal(1,"missing +N");
        if (case_count<1 || case_count>MAX_ROWS) $fatal(1,"mean fixture count outside TB capacity");
        $readmemh(fixture_path,cases,0,case_count-1);
        for(i=0;i<MAX_ROWS;i=i+1) accepted_cycle[i]=0;
        repeat(3) @(posedge clk);
        @(negedge clk); reset=0;
        wait(retired==case_count);
        @(negedge clk); in_valid=0;
        repeat(4) @(posedge clk);
        if (accepted!=case_count || retired!=case_count || inflight!=0) begin
            errors=errors+1; $display("mean accounting accepted=%0d retired=%0d inflight=%0d",accepted,retired,inflight);
        end
        if (min_issue_ii!=1 || min_retire_ii!=1) begin errors=errors+1; $display("mean II mismatch issue=%0d retire=%0d",min_issue_ii,min_retire_ii); end
        if (latency_bad!=0) errors=errors+latency_bad;
        if (errors) $fatal(1,"PHASE3C3_MEAN_FAIL errors=%0d",errors);
        $display("PHASE3C3_MEAN_PASS records=%0d accepted=%0d retired=%0d aborted=0 scalar_output_checks=%0d reciprocal_internal_checks=%0d latency_edges=2 issue_ii=%0d retire_ii=%0d errors=0",case_count,accepted,retired,signal_checks,internal_checks,min_issue_ii,min_retire_ii);
        $finish;
    end
    initial begin #5000000; $fatal(1,"Phase 3C.3 mean watchdog"); end
endmodule
