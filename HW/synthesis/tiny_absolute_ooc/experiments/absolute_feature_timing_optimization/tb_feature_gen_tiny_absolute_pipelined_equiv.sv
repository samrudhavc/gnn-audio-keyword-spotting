`timescale 1ns / 1ps
import graph_pkg::*;
module tb_feature_gen_tiny_absolute_pipelined_equiv;
    localparam integer EVENT_COUNT=32;
    logic clk=0, reset=1, auto_drive=1;
    event_type base_in_event='0, pipe_in_event='0;
    edge_type [MAX_EDGES-1:0] base_in_edges='0, pipe_in_edges='0;
    event_type base_out_event, pipe_out_event;
    edge_type [MAX_EDGES-1:0] base_out_edges, pipe_out_edges;
    logic [15:0] base_t, base_f, pipe_t, pipe_f;
    logic base_busy, pipe_busy;
    logic [31:0] events [0:EVENT_COUNT-1];
    edge_type [MAX_EDGES-1:0] edges [0:EVENT_COUNT-1];
    logic [31:0] features [0:EVENT_COUNT-1];
    logic [356:0] manual_edges;
    integer cycle_count=0, base_send=0, pipe_send=0;
    integer base_accept=0, pipe_accept=0, base_done=0, pipe_done=0;
    integer errors=0, checks=0, feature_checks=0, metadata_checks=0;
    integer base_last_accept=-1, pipe_last_accept=-1;
    integer base_min_accept=999999, pipe_min_accept=999999;
    integer base_min_latency=999999, base_max_latency=0, base_latency_sum=0;
    integer pipe_min_latency=999999, pipe_max_latency=0, pipe_latency_sum=0;
    integer base_accept_cycle [0:EVENT_COUNT-1];
    integer pipe_accept_cycle [0:EVENT_COUNT-1];
    integer manual_mode=0, manual_base_seen=0, manual_pipe_seen=0;
    integer reset_base_accept=0, reset_pipe_accept=0;
    integer reset_base_complete=0, reset_pipe_complete=0;
    event_type manual_expected_event;
    edge_type [MAX_EDGES-1:0] manual_expected_edges;
    logic [15:0] manual_expected_t, manual_expected_f;
    string fixture_dir;
    integer i, s;

    always #5 clk=~clk;

    feature_gen_tiny_absolute base_dut (
        .clk, .reset, .in_event(base_in_event), .in_edges(base_in_edges),
        .out_event(base_out_event), .out_edges(base_out_edges),
        .t_feature(base_t), .f_feature(base_f), .busy(base_busy)
    );
    feature_gen_tiny_absolute_pipelined pipe_dut (
        .clk, .reset, .in_event(pipe_in_event), .in_edges(pipe_in_edges),
        .out_event(pipe_out_event), .out_edges(pipe_out_edges),
        .t_feature(pipe_t), .f_feature(pipe_f), .busy(pipe_busy)
    );

    // Under saturation, each input is offered at the first falling edge after
    // that engine becomes idle. The two engines have independent drivers.
    always @(negedge clk) begin
        if (auto_drive) begin
            base_in_event='0; base_in_edges='0;
            if (!reset && !base_busy && base_send<EVENT_COUNT) begin
                base_in_event=events[base_send];
                base_in_edges=edges[base_send];
            end
            pipe_in_event='0; pipe_in_edges='0;
            if (!reset && !pipe_busy && pipe_send<EVENT_COUNT) begin
                pipe_in_event=events[pipe_send];
                pipe_in_edges=edges[pipe_send];
            end
        end
    end

    always @(posedge clk) begin
        cycle_count=cycle_count+1;
        if (!reset && auto_drive && base_in_event.valid && !base_busy) begin
            base_accept_cycle[base_send]=cycle_count;
            if (base_last_accept>=0 && cycle_count-base_last_accept<base_min_accept)
                base_min_accept=cycle_count-base_last_accept;
            base_last_accept=cycle_count;
            base_send=base_send+1; base_accept=base_accept+1;
        end
        if (!reset && auto_drive && pipe_in_event.valid && !pipe_busy) begin
            pipe_accept_cycle[pipe_send]=cycle_count;
            if (pipe_last_accept>=0 && cycle_count-pipe_last_accept<pipe_min_accept)
                pipe_min_accept=cycle_count-pipe_last_accept;
            pipe_last_accept=cycle_count;
            pipe_send=pipe_send+1; pipe_accept=pipe_accept+1;
        end
        #1;
        if (!reset && base_out_event.valid) begin
            if (manual_mode==2) begin
                reset_base_complete=reset_base_complete+1;
            end else if (manual_mode==1) begin
                manual_base_seen=manual_base_seen+1;
                checks=checks+1;
                if (base_out_event !== manual_expected_event || base_out_edges !== manual_expected_edges ||
                    base_t !== manual_expected_t || base_f !== manual_expected_f) begin
                    errors=errors+1; $display("baseline recovery transaction mismatch");
                end
            end else if (auto_drive) begin
                checks=checks+1; metadata_checks=metadata_checks+1; feature_checks=feature_checks+2;
                if (base_done>=EVENT_COUNT) begin errors=errors+1; $display("extra baseline output"); end
                else begin
                    if (base_out_event !== event_type'(events[base_done]) || base_out_edges !== edges[base_done]) begin
                        errors=errors+1; $display("baseline metadata/edge mismatch event=%0d",base_done);
                    end
                    if ({base_t,base_f} !== features[base_done]) begin
                        errors=errors+1; $display("baseline reference feature mismatch event=%0d exp=%h got=%h",base_done,features[base_done],{base_t,base_f});
                    end
                    base_latency_sum=base_latency_sum+cycle_count-base_accept_cycle[base_done];
                    if (cycle_count-base_accept_cycle[base_done]<base_min_latency) base_min_latency=cycle_count-base_accept_cycle[base_done];
                    if (cycle_count-base_accept_cycle[base_done]>base_max_latency) base_max_latency=cycle_count-base_accept_cycle[base_done];
                    base_done=base_done+1;
                end
            end
        end
        if (!reset && pipe_out_event.valid) begin
            if (manual_mode==2) begin
                reset_pipe_complete=reset_pipe_complete+1;
            end else if (manual_mode==1) begin
                manual_pipe_seen=manual_pipe_seen+1;
                checks=checks+1;
                if (pipe_out_event !== manual_expected_event || pipe_out_edges !== manual_expected_edges ||
                    pipe_t !== manual_expected_t || pipe_f !== manual_expected_f) begin
                    errors=errors+1; $display("pipelined recovery transaction mismatch");
                end
            end else if (auto_drive) begin
                checks=checks+1; metadata_checks=metadata_checks+1; feature_checks=feature_checks+2;
                if (pipe_done>=EVENT_COUNT) begin errors=errors+1; $display("extra pipelined output"); end
                else begin
                    if (pipe_out_event !== event_type'(events[pipe_done]) || pipe_out_edges !== edges[pipe_done]) begin
                        errors=errors+1; $display("pipelined metadata/edge mismatch event=%0d",pipe_done);
                    end
                    if ({pipe_t,pipe_f} !== features[pipe_done]) begin
                        errors=errors+1; $display("pipelined reference feature mismatch event=%0d exp=%h got=%h",pipe_done,features[pipe_done],{pipe_t,pipe_f});
                    end
                    pipe_latency_sum=pipe_latency_sum+cycle_count-pipe_accept_cycle[pipe_done];
                    if (cycle_count-pipe_accept_cycle[pipe_done]<pipe_min_latency) pipe_min_latency=cycle_count-pipe_accept_cycle[pipe_done];
                    if (cycle_count-pipe_accept_cycle[pipe_done]>pipe_max_latency) pipe_max_latency=cycle_count-pipe_accept_cycle[pipe_done];
                    pipe_done=pipe_done+1;
                end
            end
        end
    end

    task automatic recovery_check;
        reg [31:0] eword;
        reg [356:0] edgeword;
        begin
            eword=32'h00003005; // t=3, channel=1, valid=1, not last
            edgeword='0;
            manual_expected_event=event_type'(eword);
            manual_expected_edges=edgeword;
            manual_expected_t=0; manual_expected_f=0;
            manual_base_seen=0; manual_pipe_seen=0; manual_mode=1;
            @(negedge clk);
            base_in_event=event_type'(eword); pipe_in_event=event_type'(eword);
            base_in_edges=edgeword; pipe_in_edges=edgeword;
            @(posedge clk); #1;
            @(negedge clk); base_in_event='0; pipe_in_event='0;
            wait(manual_base_seen==1 && manual_pipe_seen==1);
            @(negedge clk); manual_mode=0;
        end
    endtask

    task automatic reset_after_cycles(input integer delay_cycles);
        begin
            manual_mode=2;
            @(negedge clk);
            base_in_event=event_type'(32'h00003005); pipe_in_event=event_type'(32'h00003005);
            base_in_edges='0; pipe_in_edges='0;
            @(posedge clk); #1;
            reset_base_accept=reset_base_accept+1; reset_pipe_accept=reset_pipe_accept+1;
            @(negedge clk); base_in_event='0; pipe_in_event='0;
            repeat(delay_cycles) @(posedge clk);
            @(negedge clk); reset=1;
            @(posedge clk); #1;
            @(negedge clk); reset=0; manual_mode=0;
            repeat(6) begin
                @(posedge clk); #1;
                if (base_out_event.valid || pipe_out_event.valid) begin errors=errors+1; $display("output after reset abort"); end
            end
            recovery_check();
        end
    endtask

    task automatic reset_when_pipeline_valid(input integer selector);
        begin
            manual_mode=2;
            @(negedge clk);
            base_in_event=event_type'(32'h30d404b1); pipe_in_event=event_type'(32'h30d404b1);
            base_in_edges='0; pipe_in_edges='0;
            for (s=0;s<MAX_EDGES;s=s+1) begin
                base_in_edges[s].is_connected=1'b1;
                base_in_edges[s].dt=16'(s*31);
                pipe_in_edges[s].is_connected=1'b1;
                pipe_in_edges[s].dt=16'(s*31);
            end
            @(posedge clk); #1;
            reset_base_accept=reset_base_accept+1; reset_pipe_accept=reset_pipe_accept+1;
            @(negedge clk); base_in_event='0; pipe_in_event='0;
            case(selector)
                1: wait(pipe_dut.mean_pipe.s1_valid===1'b1);
                2: wait(pipe_dut.normalize_pipe.s1_valid===1'b1);
                3: wait(pipe_dut.normalize_out_valid===1'b1);
                default: repeat(5) @(posedge clk);
            endcase
            #1;
            @(negedge clk); reset=1;
            @(posedge clk); #1;
            @(negedge clk); reset=0; manual_mode=0;
            repeat(7) begin
                @(posedge clk); #1;
                if (pipe_out_event.valid) begin errors=errors+1; $display("pipelined stale output after phase reset selector=%0d",selector); end
            end
            recovery_check();
        end
    endtask

    initial begin
        if (!$value$plusargs("DIR=%s",fixture_dir)) $fatal(1,"missing +DIR");
        $readmemh({fixture_dir,"/events.mem"},events);
        $readmemh({fixture_dir,"/edges.mem"},edges);
        $readmemh({fixture_dir,"/features.mem"},features);
        for(i=0;i<EVENT_COUNT;i=i+1) begin base_accept_cycle[i]=0; pipe_accept_cycle[i]=0; end
        repeat(3) @(posedge clk);
        @(negedge clk); reset=0;
        wait(base_done==EVENT_COUNT && pipe_done==EVENT_COUNT);
        @(negedge clk); auto_drive=0;
        reset_after_cycles(5);             // reset during slot accumulation
        reset_when_pipeline_valid(1);     // reciprocal mean token in flight
        reset_when_pipeline_valid(2);     // Q16 token in flight
        reset_when_pipeline_valid(3);     // normalization result before feature retirement
        if(base_accept!=EVENT_COUNT || pipe_accept!=EVENT_COUNT) begin errors=errors+1; $display("accepted count mismatch base=%0d pipe=%0d",base_accept,pipe_accept); end
        if(base_done!=EVENT_COUNT || pipe_done!=EVENT_COUNT) begin errors=errors+1; $display("completed count mismatch"); end
        if(reset_base_accept!=4 || reset_pipe_accept!=4 || reset_pipe_complete!=0) begin errors=errors+1; $display("reset accounting mismatch accepted=(%0d,%0d) completed=(%0d,%0d)",reset_base_accept,reset_pipe_accept,reset_base_complete,reset_pipe_complete); end
        if(errors) $fatal(1,"FEATURE_PIPELINE_EQUIV_FAIL errors=%0d checks=%0d",errors,checks);
        $display("FEATURE_PIPELINE_EQUIV_PASS events=%0d accepted=%0d completed=%0d feature_values_each=%0d checks=%0d metadata_checks=%0d base_latency_avg=%0f min=%0d max=%0d pipe_latency_avg=%0f min=%0d max=%0d accept_interval_base=%0d pipe=%0d errors=0",EVENT_COUNT,base_accept,base_done,feature_checks/2,checks,metadata_checks,real'(base_latency_sum)/EVENT_COUNT,base_min_latency,base_max_latency,real'(pipe_latency_sum)/EVENT_COUNT,pipe_min_latency,pipe_max_latency,base_min_accept,pipe_min_accept);
        $display("FEATURE_RESET_RECOVERY_PASS reset_accepted=%0d baseline_completed_before_reset=%0d baseline_aborted=%0d pipelined_completed_before_reset=%0d pipelined_aborted=%0d recovery_outputs_each=4 accumulation=1 mean_pipe=1 normalization_pipe=1 pre_retirement=1",reset_pipe_accept,reset_base_complete,reset_base_accept-reset_base_complete,reset_pipe_complete,reset_pipe_accept-reset_pipe_complete);
        $finish;
    end
    initial begin #10000000; $fatal(1,"feature equivalence watchdog"); end
endmodule
