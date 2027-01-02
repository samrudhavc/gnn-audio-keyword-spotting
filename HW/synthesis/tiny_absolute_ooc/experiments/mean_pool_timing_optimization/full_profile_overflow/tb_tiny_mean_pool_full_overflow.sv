`timescale 1ns/1ps

module tb_tiny_mean_pool_full_overflow;
    localparam int CHANNELS = 64;
    localparam int MAX_EVENTS = 16384;
    logic clk = 1'b0;
    always #5 clk = ~clk;
    logic reset = 1'b1, in_valid = 1'b0, in_last = 1'b0, out_ready = 1'b0;
    logic [7:0] in_features [0:CHANNELS-1];
    logic gold_in_ready, pipe_in_ready, gold_out_valid, pipe_out_valid;
    logic gold_out_error, pipe_out_error;
    logic [7:0] gold_out_features [0:CHANNELS-1];
    logic [7:0] pipe_out_features [0:CHANNELS-1];
    integer cycle_count = 0, accepted_events = 0, completed_outputs = 0;
    integer divider_issues = 0, divider_retires = 0, errors = 0;
    integer final_accept_cycle = -1, gold_latency = -1, pipe_latency = -1;

    tiny_mean_pool #(.CHANNELS(CHANNELS), .MAX_EVENTS(MAX_EVENTS),
        .COUNT_WIDTH(15), .SUM_WIDTH(22)) golden (
        .clk, .reset, .in_valid, .in_last, .in_features,
        .in_ready(gold_in_ready), .out_valid(gold_out_valid), .out_ready,
        .out_error(gold_out_error), .out_features(gold_out_features));

    tiny_mean_pool_pipelined #(.CHANNELS(CHANNELS), .MAX_EVENTS(MAX_EVENTS),
        .COUNT_WIDTH(15), .SUM_WIDTH(22), .CHANNEL_WIDTH(6)) experimental (
        .clk, .reset, .in_valid, .in_last, .in_features,
        .in_ready(pipe_in_ready), .out_valid(pipe_out_valid), .out_ready,
        .out_error(pipe_out_error), .out_features(pipe_out_features));

    always @(posedge clk) begin
        if (!reset) begin
            cycle_count <= cycle_count + 1;
            if (in_valid && gold_in_ready && pipe_in_ready) begin
                accepted_events <= accepted_events + 1;
                if (in_last) final_accept_cycle <= cycle_count;
            end
            if (experimental.divider_in_valid) divider_issues <= divider_issues + 1;
            if (experimental.divider_out_valid) divider_retires <= divider_retires + 1;
            if (gold_out_valid && out_ready) completed_outputs <= completed_outputs + 1;
        end
    end

    task automatic fail(input string message);
        begin
            $display("OVERFLOW_FAIL cycle=%0d %s", cycle_count, message);
            errors = errors + 1;
        end
    endtask

    task automatic send_event(input logic last, input integer pattern);
        begin
            @(negedge clk);
            while (!(gold_in_ready && pipe_in_ready)) @(negedge clk);
            for (int ch = 0; ch < CHANNELS; ch++) in_features[ch] = (pattern + ch*17) & 8'hff;
            in_last = last;
            in_valid = 1'b1;
            @(posedge clk);
            if (!(gold_in_ready && pipe_in_ready)) fail("ready differed at accepted input edge");
            @(negedge clk);
            in_valid = 1'b0;
            in_last = 1'b0;
        end
    endtask

    task automatic await_and_check_output(input logic expected_error,
                                          input logic [7:0] expected_byte,
                                          input string label_text);
        integer watchdog;
        begin
            watchdog = 0;
            while (!gold_out_valid && watchdog < 20000) begin
                @(negedge clk); watchdog = watchdog + 1;
            end
            if (!gold_out_valid) fail({label_text, ": golden output watchdog"});
            else gold_latency = cycle_count - final_accept_cycle;
            watchdog = 0;
            while (!pipe_out_valid && watchdog < 20000) begin
                @(negedge clk); watchdog = watchdog + 1;
            end
            if (!pipe_out_valid) fail({label_text, ": pipelined output watchdog"});
            else pipe_latency = cycle_count - final_accept_cycle;
            if (gold_out_valid && pipe_out_valid) begin
                if (gold_out_error !== expected_error || pipe_out_error !== expected_error)
                    fail({label_text, ": error flag mismatch"});
                for (int ch = 0; ch < CHANNELS; ch++) begin
                    if (gold_out_features[ch] !== (expected_error ? expected_byte : ((29 + ch*17) & 8'hff)) ||
                        pipe_out_features[ch] !== (expected_error ? expected_byte : ((29 + ch*17) & 8'hff)))
                        fail({label_text, ": output byte mismatch channel ", $sformatf("%0d", ch)});
                    if (gold_out_features[ch] !== pipe_out_features[ch])
                        fail({label_text, ": golden/pipelined byte mismatch"});
                end
            end
            repeat (7) begin
                @(negedge clk);
                if (!(gold_out_valid && pipe_out_valid)) fail({label_text, ": valid dropped under backpressure"});
                if (gold_out_error !== expected_error || pipe_out_error !== expected_error)
                    fail({label_text, ": error changed under backpressure"});
                for (int ch = 0; ch < CHANNELS; ch++)
                    if (gold_out_features[ch] !== (expected_error ? expected_byte : ((29 + ch*17) & 8'hff)) ||
                        pipe_out_features[ch] !== (expected_error ? expected_byte : ((29 + ch*17) & 8'hff)))
                        fail({label_text, ": output changed under backpressure"});
            end
            @(negedge clk); out_ready = 1'b1;
            @(posedge clk);
            @(negedge clk); out_ready = 1'b0;
        end
    endtask

    initial begin
        for (int ch = 0; ch < CHANNELS; ch++) in_features[ch] = 0;
        repeat (4) @(posedge clk);
        @(negedge clk); reset = 1'b0;

        // 16,384 legal events, then overflow, continued drain, and final marker.
        for (int event_idx = 0; event_idx < MAX_EVENTS; event_idx++) send_event(1'b0, 255);
        send_event(1'b0, 31);
        send_event(1'b0, 97);
        send_event(1'b1, 173);
        await_and_check_output(1'b1, 8'h00, "overflowed sample");

        // Reset must clear the sticky error and discard all prior sums.
        @(negedge clk); reset = 1'b1;
        repeat (3) @(posedge clk);
        @(negedge clk); reset = 1'b0;
        send_event(1'b1, 29);
        await_and_check_output(1'b0, 8'd29, "post-reset sample");

        if (accepted_events != MAX_EVENTS + 4)
            fail($sformatf("accepted event total was %0d", accepted_events));
        if (completed_outputs != 2) fail($sformatf("completed outputs was %0d", completed_outputs));
        if (divider_issues != CHANNELS || divider_retires != CHANNELS)
            fail($sformatf("divider token issue=%0d retire=%0d expected=%0d",
                           divider_issues, divider_retires, CHANNELS));
        $display("FULL_PROFILE_OVERFLOW accepted=%0d outputs=%0d divider_issues=%0d divider_retires=%0d gold_latency=%0d piped_latency=%0d errors=%0d",
                 accepted_events, completed_outputs, divider_issues, divider_retires,
                 gold_latency, pipe_latency, errors);
        if (errors != 0) $fatal(1, "full-profile overflow regression failed");
        $finish;
    end
endmodule
