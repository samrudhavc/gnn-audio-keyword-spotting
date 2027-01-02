`timescale 1ns/1ps
import graph_pkg::*;
module tb_phase3c3_recovery_latency;
    logic clk=0,reset=1;
    event_type bin='0,pin='0,bout,pout;
    edge_type [MAX_EDGES-1:0] bedges='0,pedges='0,bout_edges,pout_edges;
    logic [15:0] bt,bf,pt,pf;
    logic bb,pb;
    integer cycle_count=0,base_accept=0,pipe_accept=0,base_done=0,pipe_done=0;
    integer base_aborted=0,pipe_aborted=0,base_accept_cycle=-1,pipe_accept_cycle=-1;
    integer base_latency=-1,pipe_latency=-1,errors=0;
    integer probing=0,base_probe_retired=0,pipe_probe_retired=0;
    event_type expected_event;

    always #5 clk=~clk;
    always @(posedge clk) cycle_count=cycle_count+1;
    always @(posedge clk) begin
        #1;
        if(probing && !reset && bout.valid) begin
            base_probe_retired=base_probe_retired+1;
            if(bout!==expected_event || bout_edges!=='0 || bt!==16'd0 || bf!==16'd0) begin errors=errors+1; $display("protected probe output mismatch"); end
        end
        if(probing && !reset && pout.valid) begin
            pipe_probe_retired=pipe_probe_retired+1;
            if(pout!==expected_event || pout_edges!=='0 || pt!==16'd0 || pf!==16'd0) begin errors=errors+1; $display("experimental probe output mismatch"); end
        end
    end
    feature_gen_tiny_absolute base_dut(.clk,.reset,.in_event(bin),.in_edges(bedges),.out_event(bout),.out_edges(bout_edges),.t_feature(bt),.f_feature(bf),.busy(bb));
    feature_gen_tiny_absolute_pipelined pipe_dut(.clk,.reset,.in_event(pin),.in_edges(pedges),.out_event(pout),.out_edges(pout_edges),.t_feature(pt),.f_feature(pf),.busy(pb));

    initial begin
        expected_event=event_type'(32'h00003005); // t=3, channel=1, valid=1
        repeat(3) @(posedge clk);
        @(negedge clk); reset=0;
        @(negedge clk);
        if(bb||pb) $fatal(1,"engines not idle before reset-latency probe");
        bin=expected_event; pin=expected_event; bedges='0; pedges='0;
        @(posedge clk); #1; base_accept=base_accept+1; pipe_accept=pipe_accept+1; probing=1;
        @(negedge clk); bin='0; pin='0;
        // Reset after the optimized normalization token becomes valid, before
        // SEND_OUTPUT can retire the aborted probe.
        wait(pipe_dut.normalize_out_valid===1'b1);
        @(negedge clk); reset=1;
        @(posedge clk); #1;
        @(negedge clk); reset=0;
        probing=0;
        base_done=base_probe_retired; pipe_done=pipe_probe_retired;
        base_aborted=1-base_probe_retired; pipe_aborted=1-pipe_probe_retired;
        if(pipe_probe_retired!=0) begin errors=errors+1; $display("experimental probe unexpectedly retired before reset"); end
        repeat(4) begin
            @(posedge clk); #1;
            if(bout.valid||pout.valid) begin errors=errors+1; $display("stale output before recovery acceptance"); end
        end
        @(negedge clk);
        if(bb||pb) $fatal(1,"engines not idle for recovery transaction");
        bin=expected_event; pin=expected_event;
        @(posedge clk); #1;
        base_accept_cycle=cycle_count; pipe_accept_cycle=cycle_count;
        base_accept=base_accept+1; pipe_accept=pipe_accept+1;
        @(negedge clk); bin='0; pin='0;
        fork
            begin
                wait(bout.valid===1'b1); #1; base_latency=cycle_count-base_accept_cycle;
                if(bout!==expected_event || bout_edges!=='0 || bt!==16'd0 || bf!==16'd0) begin errors=errors+1; $display("protected recovery output mismatch"); end
                base_done=base_done+1;
            end
            begin
                wait(pout.valid===1'b1); #1; pipe_latency=cycle_count-pipe_accept_cycle;
                if(pout!==expected_event || pout_edges!=='0 || pt!==16'd0 || pf!==16'd0) begin errors=errors+1; $display("experimental recovery output mismatch"); end
                pipe_done=pipe_done+1;
            end
        join
        if(base_accept!=base_done+base_aborted || pipe_accept!=pipe_done+pipe_aborted) begin errors=errors+1; $display("recovery accounting mismatch"); end
        if(base_latency!=24 || pipe_latency!=29) begin errors=errors+1; $display("recovery latency changed base=%0d experimental=%0d",base_latency,pipe_latency); end
        if(errors) $fatal(1,"PHASE3C3_RECOVERY_FAIL errors=%0d",errors);
        $display("PHASE3C3_RECOVERY_LATENCY_PASS accepted_protected=%0d completed_protected=%0d aborted_protected=%0d accepted_experimental=%0d completed_experimental=%0d aborted_experimental=%0d protected_recovery_latency=%0d experimental_recovery_latency=%0d errors=0",base_accept,base_done,base_aborted,pipe_accept,pipe_done,pipe_aborted,base_latency,pipe_latency);
        $finish;
    end
    initial begin #1000000; $fatal(1,"recovery latency watchdog"); end
endmodule
