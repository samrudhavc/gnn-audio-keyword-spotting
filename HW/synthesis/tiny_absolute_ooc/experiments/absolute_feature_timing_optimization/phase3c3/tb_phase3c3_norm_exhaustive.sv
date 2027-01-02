`timescale 1ns/1ps
module tb_phase3c3_norm_exhaustive;
    localparam integer TOTAL=1048576;
    logic clk=0, reset=1, in_valid=0;
    logic [19:0] in_mean_t=0;
    logic [9:0] in_mean_f=0;
    logic [15:0] in_tag=0;
    logic out_valid;
    logic [15:0] out_feature_t,out_feature_f,out_tag;
    logic [16:0] out_floor_q_t,out_floor_q_f;
    logic [19:0] out_remainder_t;
    logic [9:0] out_remainder_f;
    integer sent=0,accepted=0,retired=0,cycle_count=0,start_cycle=-1;
    integer errors=0,record_checks=0,scalar_checks=0,unique_channels=0;
    integer min_issue_ii=999999,min_retire_ii=999999,last_issue=-1,last_retire=-1;
    integer idx;
    logic [1023:0] channel_seen='0;
    longint unsigned numerator_t,numerator_f,q_t,r_t,q_f,r_f,rounded_t,rounded_f;

    always #5 clk=~clk;
    tiny_absolute_q16_normalization dut (
        .clk,.reset,.in_valid,.in_mean_t,.in_mean_f,.in_tag,
        .out_valid,.out_feature_t,.out_feature_f,.out_floor_q_t,.out_floor_q_f,
        .out_remainder_t,.out_remainder_f,.out_tag
    );

    always @(negedge clk) begin
        if (reset || sent>=TOTAL) in_valid=0;
        else begin
            in_mean_t=20'(sent);
            in_mean_f=10'(sent%1024);
            in_tag=16'(sent);
            in_valid=1;
            sent=sent+1;
        end
    end

    always @(posedge clk) begin
        cycle_count=cycle_count+1;
        if (!reset && in_valid) begin
            if (accepted==0) start_cycle=cycle_count;
            if (last_issue>=0 && cycle_count-last_issue<min_issue_ii) min_issue_ii=cycle_count-last_issue;
            last_issue=cycle_count;
            if (!channel_seen[in_mean_f]) begin channel_seen[in_mean_f]=1; unique_channels=unique_channels+1; end
            accepted=accepted+1;
        end
        #1;
        if (!reset && out_valid) begin
            idx=retired;
            if (idx>=TOTAL) begin errors=errors+1; $display("normalization extra output"); end
            else begin
                numerator_t=64'(idx)*64'd65535;
                q_t=numerator_t/64'd1000000; r_t=numerator_t%64'd1000000;
                rounded_t=q_t;
                if ((2*r_t>64'd1000000) || ((2*r_t==64'd1000000) && q_t[0])) rounded_t=q_t+1;
                if (rounded_t>64'd65535) rounded_t=64'd65535;
                numerator_f=64'(idx%1024)*64'd65535;
                q_f=numerator_f/64'd700; r_f=numerator_f%64'd700;
                rounded_f=q_f;
                if ((2*r_f>64'd700) || ((2*r_f==64'd700) && q_f[0])) rounded_f=q_f+1;
                if (rounded_f>64'd65535) rounded_f=64'd65535;
                if (out_tag !== 16'(idx)) begin errors=errors+1; $display("normalization tag/order mismatch idx=%0d tag=%0d",idx,out_tag); end
                if (out_floor_q_t !== q_t[16:0] || out_remainder_t !== r_t[19:0] || out_feature_t !== rounded_t[15:0]) begin
                    errors=errors+1; $display("timestamp exhaustive mismatch mean=%0d",idx);
                end
                if (out_floor_q_f !== q_f[16:0] || out_remainder_f !== r_f[9:0] || out_feature_f !== rounded_f[15:0]) begin
                    errors=errors+1; $display("channel exhaustive mismatch mean=%0d",idx%1024);
                end
                if (cycle_count-(start_cycle+idx)!=2) begin errors=errors+1; $display("normalization latency mismatch idx=%0d",idx); end
                scalar_checks=scalar_checks+8;
                record_checks=record_checks+1;
                if(last_retire>=0 && cycle_count-last_retire<min_retire_ii) min_retire_ii=cycle_count-last_retire;
                last_retire=cycle_count;
                retired=retired+1;
            end
        end
    end

    initial begin
        repeat(3) @(posedge clk);
        @(negedge clk); reset=0;
        wait(retired==TOTAL);
        @(negedge clk); in_valid=0;
        repeat(4) @(posedge clk);
        if(accepted!=TOTAL || retired!=TOTAL || unique_channels!=1024) begin
            errors=errors+1; $display("exhaustive accounting accepted=%0d retired=%0d unique_channels=%0d",accepted,retired,unique_channels);
        end
        if(min_issue_ii!=1 || min_retire_ii!=1) begin errors=errors+1; $display("normalization II mismatch"); end
        if(errors) $fatal(1,"PHASE3C3_NORM_FAIL errors=%0d",errors);
        $display("PHASE3C3_NORM_EXHAUSTIVE_PASS timestamp_unique=1048576 channel_unique=1024 channel_repeated_records=1047552 accepted=%0d retired=%0d output_records=%0d scalar_checks=%0d latency_edges=2 issue_ii=%0d retire_ii=%0d errors=0",accepted,retired,record_checks,scalar_checks,min_issue_ii,min_retire_ii);
        $finish;
    end
    initial begin #20000000; $fatal(1,"Phase 3C.3 normalization watchdog"); end
endmodule
