`timescale 1ns / 1ps
import graph_pkg::*;

module tb_generate_graph_tiny_absolute_edges;
    parameter int CAPACITY = 12000;
    logic clk = 0, reset = 1;
    logic ready, busy;
    event_type in_event, out_event;
    edge_type [MAX_EDGES-1:0] out_edges;
    logic [15:0] t_feature, f_feature;
    logic [31:0] event_memory [0:CAPACITY-1];
    logic [356:0] edge_memory [0:CAPACITY-1];
    logic [31:0] feature_memory [0:CAPACITY-1];
    string base, path;
    integer n, expected_samples;
    integer checks = 0, errors = 0, edge_checks = 0, feature_checks = 0;
    integer events = 0, samples = 0, connected_edges = 0, expected_edges = 0;
    integer cycle_count = 0, total_latency = 0, min_latency = 1_000_000, max_latency = 0;

    always #5 clk = ~clk;
    always @(posedge clk) cycle_count <= cycle_count + 1;

    generate_graph_tiny_absolute dut (
        .clk(clk), .reset(reset), .in_event(in_event), .ready(ready), .busy(busy),
        .out_event(out_event), .out_edges(out_edges),
        .t_feature(t_feature), .f_feature(f_feature)
    );

    task automatic fail(input string what, input integer event_idx, input integer slot);
        begin
            errors++;
            if (errors <= 20)
                $display("EDGE_SCOREBOARD mismatch kind=%s event=%0d slot=%0d", what, event_idx, slot);
        end
    endtask

    initial begin : run_test
        integer start_cycle, latency, timeout;
        event_type expected_event;
        edge_type expected_edge;
        if (!$value$plusargs("BASE=%s", base) || !$value$plusargs("N=%d", n) ||
            !$value$plusargs("S=%d", expected_samples))
            $fatal(1, "required plusargs: BASE, N, S");
        if (n <= 0 || n > CAPACITY) $fatal(1, "N outside testbench capacity: %0d", n);

        path = {base, "/events.mem"};   $readmemh(path, event_memory, 0, n-1);
        path = {base, "/edges.mem"};    $readmemh(path, edge_memory, 0, n-1);
        path = {base, "/features.mem"}; $readmemh(path, feature_memory, 0, n-1);
        for (int i = 0; i < n; i++) begin
            if ($isunknown(event_memory[i]) || $isunknown(edge_memory[i]) ||
                $isunknown(feature_memory[i])) $fatal(1, "missing reference at event %0d", i);
            for (int slot = 0; slot < MAX_EDGES; slot++)
                if (edge_memory[i][slot*17]) expected_edges++;
        end

        in_event = '0;
        repeat (4) @(negedge clk);
        reset = 0;

        for (int i = 0; i < n; i++) begin
            expected_event = event_type'(event_memory[i]);
            timeout = 0;
            while (!ready) begin
                @(negedge clk); timeout++;
                if (timeout > 256) $fatal(1, "ready timeout at event %0d", i);
            end
            start_cycle = cycle_count;
            in_event = expected_event;
            @(negedge clk);
            in_event = '0;
            checks++;
            if (ready || !busy) fail("acceptance/busy", i, -1);

            timeout = 0;
            while (!out_event.valid) begin
                @(negedge clk); timeout++;
                if (timeout > 256) $fatal(1, "output timeout at event %0d", i);
            end
            latency = cycle_count - start_cycle;
            total_latency += latency;
            if (latency < min_latency) min_latency = latency;
            if (latency > max_latency) max_latency = latency;

            checks++;
            if (out_event !== expected_event) fail("event forwarding/order", i, -1);
            for (int slot = 0; slot < MAX_EDGES; slot++) begin
                expected_edge = edge_type'(edge_memory[i][slot*17 +: 17]);
                checks++; edge_checks++;
                if (out_edges[slot] !== expected_edge) fail("edge slot", i, slot);
                if (out_edges[slot].is_connected) connected_edges++;
            end
            checks += 2; feature_checks += 2;
            if (t_feature !== feature_memory[i][31:16]) fail("absolute time feature", i, -1);
            if (f_feature !== feature_memory[i][15:0]) fail("absolute channel feature", i, -1);
            if (expected_event.is_last) samples++;

            @(negedge clk);
            checks += 2;
            if (out_event.valid || !ready) fail("one-cycle valid/ready recovery", i, -1);
        end

        events = n;
        checks += 2;
        if (samples != expected_samples) fail("sample boundary count", n, -1);
        if (connected_edges != expected_edges) fail("connected edge total", n, -1);

        $display("ABSOLUTE_EDGE_SCOREBOARD events=%0d samples=%0d connected_edges=%0d checks=%0d errors=%0d",
                 events, samples, connected_edges, checks, errors);
        $display("edge_slot_checks=%0d feature_checks=%0d latency_min=%0d max=%0d avg=%0.2f",
                 edge_checks, feature_checks, min_latency, max_latency, real'(total_latency)/n);
        if (errors) $fatal(1, "ABSOLUTE_EDGE_SCOREBOARD failed");
        $finish;
    end

    initial begin
        #1000000000;
        $fatal(1, "absolute edge scoreboard watchdog");
    end
endmodule
