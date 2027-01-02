`timescale 1ns/1ps
module tb_phase3c3_arithmetic_stress;
    logic clk=0,reset=1,iv=0;
    logic [24:0] st=0; logic [13:0] sf=0; logic [4:0] count=0; logic [15:0] tag=0;
    logic mv; logic [19:0] mt; logic [9:0] mf; logic [24:0] qt; logic [13:0] qf;
    logic [4:0] rt,rf; logic [15:0] mtag;
    logic niv=0,nv; logic [19:0] nt=0; logic [9:0] nf=0; logic [15:0] ntag=0;
    logic [15:0] ft,ff,otag; logic [16:0] fq_t,fq_f; logic [19:0] nr_t; logic [9:0] nr_f;
    integer errors=0,accepted=0,retired=0,aborted=0,cycle_count=0,last_issue=-1,min_ii=999999;
    integer naccepted=0,nretired=0,naborted=0,phase,idx,wait_cycles;
    integer expected_mean[0:255], expected_fmean[0:255], expected_norm_t[0:255], expected_norm_f[0:255];
    integer expect_tag[0:255], expect_nt[0:255], expect_nf[0:255];
    integer in_count=0, out_mean_count=0, out_norm_count=0;
    integer accepted_tag[0:255], norm_tag[0:255];
    longint unsigned calc_num,calc_q,calc_r,calc_round;

    always #5 clk=~clk;
    tiny_absolute_mean_reciprocal mean_dut(.clk,.reset,.in_valid(iv),.in_sum_t(st),.in_sum_f(sf),.in_count(count),.in_tag(tag),
      .out_valid(mv),.out_mean_t(mt),.out_mean_f(mf),.out_quotient_t(qt),.out_quotient_f(qf),.out_remainder_t(rt),.out_remainder_f(rf),.out_tag(mtag));
    tiny_absolute_q16_normalization norm_dut(.clk,.reset,.in_valid(niv),.in_mean_t(nt),.in_mean_f(nf),.in_tag(ntag),
      .out_valid(nv),.out_feature_t(ft),.out_feature_f(ff),.out_floor_q_t(fq_t),.out_floor_q_f(fq_f),.out_remainder_t(nr_t),.out_remainder_f(nr_f),.out_tag(otag));

    always @(posedge clk) begin
        cycle_count=cycle_count+1;
        if(!reset && iv) begin
            if(accepted>=256) begin errors=errors+1; end else begin
                accepted_tag[accepted]=tag; expected_mean[accepted]=(st+(count>>1))/count;
                expected_fmean[accepted]=(sf+(count>>1))/count;
                if(last_issue>=0 && cycle_count-last_issue<min_ii) min_ii=cycle_count-last_issue;
                last_issue=cycle_count; accepted=accepted+1;
            end
        end
        if(!reset && niv) begin
            if(naccepted>=256) errors=errors+1;
            else begin
                expect_tag[naccepted]=ntag;
                calc_num=64'(nt)*64'd65535; calc_q=calc_num/64'd1000000; calc_r=calc_num%64'd1000000;
                calc_round=calc_q+(((2*calc_r>64'd1000000)||((2*calc_r==64'd1000000)&&calc_q[0]))?1:0);
                expected_norm_t[naccepted]=(calc_round>65535)?65535:calc_round;
                calc_num=64'(nf)*64'd65535; calc_q=calc_num/64'd700; calc_r=calc_num%64'd700;
                calc_round=calc_q+(((2*calc_r>64'd700)||((2*calc_r==64'd700)&&calc_q[0]))?1:0);
                expected_norm_f[naccepted]=(calc_round>65535)?65535:calc_round;
                naccepted=naccepted+1;
            end
        end
        #1;
        if(!reset && mv) begin
            if(out_mean_count>=accepted || mtag!==16'(accepted_tag[out_mean_count]) || mt!==20'(expected_mean[out_mean_count]) || mf!==10'(expected_fmean[out_mean_count])) begin
                errors=errors+1; $display("stress mean retirement mismatch index=%0d",out_mean_count);
            end
            out_mean_count=out_mean_count+1; retired=retired+1;
        end
        if(!reset && nv) begin
            if(out_norm_count>=naccepted || otag!==16'(expect_tag[out_norm_count]) || ft!==16'(expected_norm_t[out_norm_count]) || ff!==16'(expected_norm_f[out_norm_count])) begin
                errors=errors+1; $display("stress normalization retirement mismatch index=%0d",out_norm_count);
            end
            out_norm_count=out_norm_count+1; nretired=nretired+1;
        end
    end

    task automatic set_mean_token(input integer k);
        begin
            iv=1; count=5'(k%21+1); st=25'((k*7919)%(count*1000000+1)); sf=14'((k*313)%(count*699+1)); tag=16'(k+1);
        end
    endtask
    task automatic set_norm_token(input integer k);
        begin niv=1; nt=20'((k*104729)%1048576); nf=10'((k*37)%1024); ntag=16'(k+1000); end
    endtask
    task automatic clear_inputs; begin iv=0; niv=0; end endtask
    task automatic reset_with_tokens(input integer delay_cycles);
        integer before_m,before_n;
        begin
            before_m=accepted-out_mean_count; before_n=naccepted-out_norm_count;
            repeat(delay_cycles) @(posedge clk);
            @(negedge clk); reset=1; clear_inputs();
            @(posedge clk); #2;
            aborted=aborted+before_m; naborted=naborted+before_n;
            out_mean_count=accepted; out_norm_count=naccepted;
            @(negedge clk); reset=0;
            repeat(4) begin @(posedge clk); #2; if(mv||nv) begin errors=errors+1; $display("stale token after reset"); end end
        end
    endtask
    task automatic send_burst(input integer length,input integer gaps);
        integer k;
        begin
            for(k=0;k<length;k=k+1) begin
                @(negedge clk); set_mean_token(k+phase); set_norm_token(k+phase);
                @(posedge clk); #1;
                if(gaps && (k%3==1)) begin @(negedge clk); clear_inputs(); @(posedge clk); end
            end
            @(negedge clk); clear_inputs();
            repeat(5) @(posedge clk);
        end
    endtask
    initial begin
        repeat(3) @(posedge clk); @(negedge clk); reset=0;
        // Continuous stream, then deterministic bubbles and one-cycle pulses.
        phase=0; send_burst(80,0); phase=80; send_burst(60,1);
        // Reset with stage-1 and stage-2 tokens, and with several tokens in flight.
        @(negedge clk); set_mean_token(145); set_norm_token(145); @(posedge clk);
        reset_with_tokens(0);
        @(negedge clk); set_mean_token(146); set_norm_token(146); @(posedge clk);
        @(negedge clk); set_mean_token(147); set_norm_token(147); @(posedge clk);
        reset_with_tokens(0);
        // Recovery transactions are uniquely tagged and must retire normally.
        phase=200; send_burst(4,0);
        if(accepted!=retired+aborted || naccepted!=nretired+naborted) begin
            errors=errors+1; $display("token accounting accepted=%0d retired=%0d aborted=%0d norm=%0d/%0d/%0d",accepted,retired,aborted,naccepted,nretired,naborted);
        end
        if(errors) $fatal(1,"PHASE3C3_STRESS_FAIL errors=%0d",errors);
        $display("PHASE3C3_STRESS_PASS mean_accepted=%0d mean_retired=%0d mean_reset_flushed=%0d norm_accepted=%0d norm_retired=%0d norm_reset_flushed=%0d issue_ii=%0d errors=0",accepted,retired,aborted,naccepted,nretired,naborted,min_ii);
        $finish;
    end
    initial begin #1000000; $fatal(1,"arithmetic stress watchdog"); end
endmodule
