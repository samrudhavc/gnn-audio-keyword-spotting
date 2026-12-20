
`timescale 1ns / 1ps

import graph_pkg::*;

module tb_feature_gen_tiny;

    logic clk = 0;
    logic reset = 1;
    logic busy;

    event_type in_event;
    event_type out_event;

    edge_type [MAX_EDGES-1:0] in_edges;
    edge_type [MAX_EDGES-1:0] out_edges;

    logic [15:0] t_feature;
    logic [15:0] f_feature;

    logic [15:0] time_reference [0:20000];
    logic [15:0] channel_reference [0:100];

    integer tests = 0;
    integer errors = 0;
    integer transactions = 0;

    always #5 clk = ~clk;

    feature_gen_tiny dut (
        .clk(clk),
        .reset(reset),

        .in_event(in_event),
        .in_edges(in_edges),

        .out_event(out_event),
        .out_edges(out_edges),

        .t_feature(t_feature),
        .f_feature(f_feature),

        .busy(busy)
    );

    // =========================================
    // Send event and verify actual RTL outputs
    // =========================================

    task automatic check_features(
        input integer test_id,
        input integer expected_mean_t,
        input integer expected_mean_f
    );

        integer cycles;

        event_type saved_event;
        edge_type [MAX_EDGES-1:0] saved_edges;

        begin

            @(negedge clk);

            if (busy !== 1'b0)
                $fatal(1, "DUT unexpectedly busy");

            in_event.t = 20000;
            in_event.f = 300;
            in_event.is_last = 1;
            in_event.valid = 1;

            saved_event = in_event;
            saved_edges = in_edges;

            transactions = transactions + 1;

            @(negedge clk);

            // Verify that inputs are registered
            // internally by changing them after
            // acceptance.

            in_event = '0;
            in_edges = '0;

            cycles = 0;

            while (out_event.valid !== 1'b1) begin

                @(negedge clk);

                cycles = cycles + 1;

                if (cycles > 100)
                    $fatal(1, "Output timeout");

            end

            // Check time feature

            tests = tests + 1;

            if (
                t_feature !==
                time_reference[expected_mean_t]
            ) begin

                errors = errors + 1;

                $display(
                    "FAIL TIME test=%0d mean=%0d RTL=%0d SW=%0d",
                    test_id,
                    expected_mean_t,
                    t_feature,
                    time_reference[expected_mean_t]
                );

            end

            // Check channel feature

            tests = tests + 1;

            if (
                f_feature !==
                channel_reference[expected_mean_f]
            ) begin

                errors = errors + 1;

                $display(
                    "FAIL CHANNEL test=%0d mean=%0d RTL=%0d SW=%0d",
                    test_id,
                    expected_mean_f,
                    f_feature,
                    channel_reference[expected_mean_f]
                );

            end

            // Check event forwarding

            tests = tests + 1;

            if (out_event !== saved_event) begin

                errors = errors + 1;

                $display(
                    "FAIL EVENT test=%0d",
                    test_id
                );

            end

            // Check edge forwarding

            tests = tests + 1;

            if (out_edges !== saved_edges) begin

                errors = errors + 1;

                $display(
                    "FAIL EDGES test=%0d",
                    test_id
                );

            end

            // Check output valid pulse

            @(negedge clk);

            tests = tests + 1;

            if (out_event.valid !== 1'b0) begin

                errors = errors + 1;

                $display(
                    "FAIL VALID PULSE test=%0d",
                    test_id
                );

            end

        end

    endtask

    // =========================================
    // Main test sequence
    // =========================================

    initial begin

        in_event = '0;
        in_edges = '0;

        $readmemh(
            "tiny_time_reference.mem",
            time_reference
        );

        $readmemh(
            "tiny_channel_reference.mem",
            channel_reference
        );

        // Check that reference files were loaded

        if (time_reference[0] !== 16'h0000 ||
            time_reference[20000] !== 16'hFFFF ||
            channel_reference[0] !== 16'h0000 ||
            channel_reference[100] !== 16'hFFFF)
            $fatal(1, "Reference memory loading failed");

        repeat (4) @(negedge clk);

        reset = 0;

        // =====================================
        // PHASE 1: Functional tests
        // =====================================

        $display("");
        $display("PHASE 1: FUNCTIONAL TESTS");

        // Test 1: No neighbours

        in_edges = '0;
        check_features(1, 0, 0);

        // Test 2: Same channel

        in_edges = '0;
        in_edges[0].is_connected = 1;
        in_edges[0].dt = 1000;

        check_features(2, 1000, 0);

        // Test 3: Positive channel offset

        in_edges = '0;
        in_edges[1].is_connected = 1;
        in_edges[1].dt = 1000;

        check_features(3, 1000, 10);

        // Test 4: Negative channel offset

        in_edges = '0;
        in_edges[20].is_connected = 1;
        in_edges[20].dt = 1000;

        check_features(4, 1000, 10);

        // Test 5: Temporal boundary

        in_edges = '0;
        in_edges[20].is_connected = 1;
        in_edges[20].dt = 20000;

        check_features(5, 20000, 10);

        // Test 6: Channel boundary

        in_edges = '0;
        in_edges[11].is_connected = 1;
        in_edges[11].dt = 1000;

        check_features(6, 1000, 100);

        // Test 7: Multiple neighbours

        in_edges = '0;
        in_edges[20].is_connected = 1;
        in_edges[20].dt = 2000;

        in_edges[1].is_connected = 1;
        in_edges[1].dt = 1000;

        check_features(7, 1500, 10);

        // Test 8: Equal timestamps

        in_edges = '0;
        in_edges[20].is_connected = 1;
        in_edges[20].dt = 0;

        check_features(8, 0, 10);

        // Test 9: All 21 neighbours

        in_edges = '0;

        for (int i = 0; i < MAX_EDGES; i++) begin
            in_edges[i].is_connected = 1;
            in_edges[i].dt = 1000;
        end

        check_features(9, 1000, 52);

        // Test 10: Fractional time mean

        in_edges = '0;

        in_edges[0].is_connected = 1;
        in_edges[0].dt = 1000;

        in_edges[1].is_connected = 1;
        in_edges[1].dt = 1001;

        check_features(10, 1001, 5);

        // Test 11: Quantization correction

        in_edges = '0;
        in_edges[0].is_connected = 1;
        in_edges[0].dt = 3243;

        check_features(11, 3243, 0);

        // Test 12: Maximum accumulation

        in_edges = '0;

        for (int i = 0; i < MAX_EDGES; i++) begin
            in_edges[i].is_connected = 1;
            in_edges[i].dt = 20000;
        end

        check_features(12, 20000, 52);

        $display(
            "Functional phase completed. Errors=%0d",
            errors
        );

        // =====================================
        // PHASE 2: Exhaustive time verification
        // =====================================

        $display("");
        $display("PHASE 2: EXHAUSTIVE TIME TEST");

        for (int i = 0; i <= 20000; i++) begin

            in_edges = '0;

            in_edges[0].is_connected = 1;
            in_edges[0].dt = i;

            check_features(1000+i, i, 0);

            if ((i % 2000) == 0)
                $display(
                    "Time progress: %0d / 20000",
                    i
                );

        end

        $display("Time values verified: 20001");

        // =====================================
        // PHASE 3: Channel verification
        //
        // Single neighbours produce offsets
        // 0, 10, 20, ... 100.
        // =====================================

        $display("");
        $display("PHASE 3: CHANNEL OFFSET TEST");

        for (int i = 0; i <= 10; i++) begin

            in_edges = '0;

            in_edges[i].is_connected = 1;
            in_edges[i].dt = 1000;

            check_features(
                30000+i,
                1000,
                i*10
            );

        end

        // Negative channel offsets

        for (int i = 11; i < MAX_EDGES; i++) begin

            in_edges = '0;

            in_edges[i].is_connected = 1;
            in_edges[i].dt = 1000;

            check_features(
                30000+i,
                1000,
                (MAX_EDGES-i)*10
            );

        end

        // =====================================
        // Final report
        // =====================================

        $display("");
        $display("================================");
        $display("FEATURE GENERATOR VERIFICATION");
        $display("================================");

        $display(
            "TRANSACTIONS : %0d",
            transactions
        );

        $display(
            "TOTAL CHECKS : %0d",
            tests
        );

        $display(
            "ERRORS       : %0d",
            errors
        );

        if (errors == 0)
            $display(
                "ALL FEATURE GENERATOR TESTS PASSED"
            );
        else
            $fatal(
                1,
                "FEATURE GENERATOR TEST FAILED"
            );

        $display("================================");

        $finish;

    end

    // 20 ms global simulation timeout

    initial begin

        #20000000;

        $fatal(1, "Global simulation timeout");

    end

endmodule
