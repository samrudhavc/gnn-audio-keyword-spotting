`timescale 1ns / 1ps

import graph_pkg::*;

module tb_generate_graph_tiny_random;

    localparam integer NUM_EVENTS = 4671;
    localparam integer NUM_SAMPLES = 20;
    localparam integer EXPECTED_EDGES = 19427;

    logic clk = 0;
    logic reset = 1;

    logic ready;
    logic busy;

    event_type in_event;
    event_type out_event;

    edge_type [MAX_EDGES-1:0] out_edges;

    logic [15:0] t_feature;
    logic [15:0] f_feature;

    logic [31:0] event_memory [0:NUM_EVENTS-1];

    logic [356:0] edge_memory [0:NUM_EVENTS-1];

    logic [31:0] feature_memory [0:NUM_EVENTS-1];

    integer tests = 0;
    integer errors = 0;
    integer transactions = 0;

    integer samples_completed = 0;
    integer connected_edges = 0;

    integer edge_errors = 0;
    integer feature_errors = 0;
    integer protocol_errors = 0;

    integer cycle_count = 0;

    integer min_latency = 1000000;
    integer max_latency = 0;
    integer total_latency = 0;

    always #5 clk = ~clk;

    always @(posedge clk)
        cycle_count <= cycle_count + 1;

    generate_graph_tiny dut (
        .clk(clk),
        .reset(reset),
        .in_event(in_event),
        .ready(ready),
        .busy(busy),
        .out_event(out_event),
        .out_edges(out_edges),
        .t_feature(t_feature),
        .f_feature(f_feature)
    );

    task automatic check_protocol(
        input logic condition,
        input integer check_id,
        input integer event_index
    );
        begin

            tests = tests + 1;

            if (condition !== 1'b1) begin

                errors = errors + 1;
                protocol_errors = protocol_errors + 1;

                if (errors <= 20)
                    $display(
                        "PROTOCOL ERROR event=%0d check=%0d",
                        event_index,
                        check_id
                    );

            end

        end
    endtask

    task automatic verify_event(
        input integer event_index
    );

        event_type expected_event;

        edge_type expected_edge;

        integer timeout;
        integer start_cycle;
        integer latency;

        begin

            expected_event =
                event_memory[event_index];

            @(negedge clk);

            timeout = 0;

            while (ready !== 1'b1) begin

                @(negedge clk);

                timeout = timeout + 1;

                if (timeout > 200)
                    $fatal(1, "Ready timeout");

            end

            in_event = expected_event;

            start_cycle = cycle_count;

            transactions = transactions + 1;

            @(negedge clk);

            in_event = '0;

            check_protocol(
                ready === 1'b0,
                1,
                event_index
            );

            timeout = 0;

            while (out_event.valid !== 1'b1) begin

                @(negedge clk);

                timeout = timeout + 1;

                if (timeout > 200)
                    $fatal(1, "Output timeout");

            end

            latency = cycle_count - start_cycle;

            total_latency = total_latency + latency;

            if (latency < min_latency)
                min_latency = latency;

            if (latency > max_latency)
                max_latency = latency;

            // Verify event forwarding.

            check_protocol(
                out_event === expected_event,
                2,
                event_index
            );

            // Compare all 21 edge slots.

            for (int slot = 0;
                 slot < MAX_EDGES;
                 slot++) begin

                expected_edge =
                    edge_memory[event_index]
                    [slot*17 +: 17];

                tests = tests + 1;

                if (out_edges[slot] !== expected_edge) begin

                    errors = errors + 1;
                    edge_errors = edge_errors + 1;

                    if (errors <= 20)
                        $display(
                            "EDGE ERROR event=%0d slot=%0d RTL=%h SW=%h",
                            event_index,
                            slot,
                            out_edges[slot],
                            expected_edge
                        );

                end

                if (out_edges[slot].is_connected)
                    connected_edges =
                        connected_edges + 1;

            end

            // Compare quantized time feature.

            tests = tests + 1;

            if (
                t_feature !==
                feature_memory[event_index][31:16]
            ) begin

                errors = errors + 1;
                feature_errors = feature_errors + 1;

                if (errors <= 20)
                    $display(
                        "TIME ERROR event=%0d RTL=%h SW=%h",
                        event_index,
                        t_feature,
                        feature_memory[event_index][31:16]
                    );

            end

            // Compare quantized channel feature.

            tests = tests + 1;

            if (
                f_feature !==
                feature_memory[event_index][15:0]
            ) begin

                errors = errors + 1;
                feature_errors = feature_errors + 1;

                if (errors <= 20)
                    $display(
                        "CHANNEL ERROR event=%0d RTL=%h SW=%h",
                        event_index,
                        f_feature,
                        feature_memory[event_index][15:0]
                    );

            end

            if (expected_event.is_last) begin

                samples_completed =
                    samples_completed + 1;

                $display(
                    "Sample %0d/%0d completed | Events=%0d | Errors=%0d",
                    samples_completed,
                    NUM_SAMPLES,
                    transactions,
                    errors
                );

            end

            @(negedge clk);

            check_protocol(
                out_event.valid === 1'b0,
                3,
                event_index
            );

            check_protocol(
                ready === 1'b1,
                4,
                event_index
            );

        end

    endtask

    initial begin

        in_event = '0;

        $readmemh(
            "random_events.mem",
            event_memory
        );

        $readmemh(
            "random_edges.mem",
            edge_memory
        );

        $readmemh(
            "random_features.mem",
            feature_memory
        );

        // Validate loaded reference data.

        if (
            event_memory[0] !== 32'h00000095 ||
            feature_memory[0] !== 32'h00000000 ||
            edge_memory[0] !== 357'b0
        )
            $fatal(1, "Reference loading failed");

        for (int i = 0; i < NUM_EVENTS; i++) begin

            if (
                $isunknown(event_memory[i]) ||
                $isunknown(edge_memory[i]) ||
                $isunknown(feature_memory[i])
            )
                $fatal(
                    1,
                    "Missing reference data at event %0d",
                    i
                );

        end

        repeat (4) @(negedge clk);

        reset = 0;

        $display("");
        $display("================================");
        $display("RANDOM GRAPH RTL VERIFICATION");
        $display("================================");

        $display("Expected samples : %0d", NUM_SAMPLES);
        $display("Expected events  : %0d", NUM_EVENTS);
        $display("Expected edges   : %0d", EXPECTED_EDGES);

        // No reset between samples.
        // Verify automatic is_last context clearing.

        for (int i = 0; i < NUM_EVENTS; i++) begin

            verify_event(i);

            if ((i + 1) % 500 == 0)
                $display(
                    "Progress: %0d/%0d events",
                    i + 1,
                    NUM_EVENTS
                );

        end

        // Verify final totals.

        check_protocol(
            samples_completed == NUM_SAMPLES,
            5,
            NUM_EVENTS
        );

        check_protocol(
            connected_edges == EXPECTED_EDGES,
            6,
            NUM_EVENTS
        );

        check_protocol(
            transactions == NUM_EVENTS,
            7,
            NUM_EVENTS
        );

        $display("");
        $display("================================");
        $display("FINAL RANDOM VERIFICATION REPORT");
        $display("================================");

        $display(
            "SAMPLES          : %0d",
            samples_completed
        );

        $display(
            "TRANSACTIONS     : %0d",
            transactions
        );

        $display(
            "CONNECTED EDGES  : %0d",
            connected_edges
        );

        $display(
            "TOTAL CHECKS     : %0d",
            tests
        );

        $display(
            "EDGE ERRORS      : %0d",
            edge_errors
        );

        $display(
            "FEATURE ERRORS   : %0d",
            feature_errors
        );

        $display(
            "PROTOCOL ERRORS  : %0d",
            protocol_errors
        );

        $display(
            "TOTAL ERRORS     : %0d",
            errors
        );

        $display(
            "MIN LATENCY      : %0d cycles",
            min_latency
        );

        $display(
            "MAX LATENCY      : %0d cycles",
            max_latency
        );

        $display(
            "AVG LATENCY      : %0.2f cycles",
            real'(total_latency) / transactions
        );

        if (errors == 0)
            $display(
                "ALL RANDOM GRAPH TESTS PASSED"
            );
        else
            $fatal(
                1,
                "RANDOM GRAPH VERIFICATION FAILED"
            );

        $display("================================");

//        $finish;

    end

    initial begin

        #10000000;

        $fatal(1, "Global simulation timeout");

    end

endmodule