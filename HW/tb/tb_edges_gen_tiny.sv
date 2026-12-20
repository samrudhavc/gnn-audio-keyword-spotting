`timescale 1ns / 1ps

import graph_pkg::*;

module tb_edges_gen_tiny;

    logic clk = 0;
    logic reset = 1;
    logic busy;

    event_type in_event;
    event_type out_event;

    edge_type [MAX_EDGES-1:0] out_edges;

    integer tests = 0;
    integer errors = 0;

    // 100 MHz clock
    always #5 clk = ~clk;

    edges_gen_tiny dut (
        .clk(clk),
        .reset(reset),
        .in_event(in_event),
        .out_event(out_event),
        .out_edges(out_edges),
        .busy(busy)
    );

    // Reset graph context
    task automatic reset_graph;
        begin
            @(negedge clk);
            reset = 1;
            in_event = '0;

            repeat (3) @(negedge clk);

            reset = 0;
        end
    endtask

    // Send one event and wait for output
    task automatic send_event(
        input integer t,
        input integer f,
        input logic last
    );
        begin

            wait (busy == 0);

            @(negedge clk);

            in_event.t = t;
            in_event.f = f;
            in_event.is_last = last;
            in_event.valid = 1;

            @(negedge clk);

            in_event.valid = 0;

            wait (out_event.valid == 1);

            @(negedge clk);

            if (
                out_event.t !== t[T_WIDTH-1:0] ||
                out_event.f !== f[F_WIDTH-1:0] ||
                out_event.is_last !== last
            ) begin
                errors = errors + 1;
                $display("FAIL: Output event mismatch");
            end

        end
    endtask

    // Check one edge slot
    task automatic check_edge(
        input integer slot,
        input logic expected_connected,
        input integer expected_dt
    );
        begin

            tests = tests + 1;

            if (
                out_edges[slot].is_connected
                    !== expected_connected ||
                out_edges[slot].dt
                    !== expected_dt[PRECISION_GEN-1:0]
            ) begin

                errors = errors + 1;

                $display(
                    "FAIL slot=%0d connected=%0d dt=%0d expected=%0d,%0d",
                    slot,
                    out_edges[slot].is_connected,
                    out_edges[slot].dt,
                    expected_connected,
                    expected_dt
                );

            end else begin

                $display(
                    "PASS slot=%0d connected=%0d dt=%0d",
                    slot,
                    expected_connected,
                    expected_dt
                );

            end

        end
    endtask

    // Check total connected edges
    task automatic check_count(
        input integer expected
    );

        integer count;

        begin

            count = 0;

            for (integer i = 0; i < MAX_EDGES; i++) begin

                if (out_edges[i].is_connected === 1'b1)
                    count = count + 1;

            end

            tests = tests + 1;

            if (count != expected) begin

                errors = errors + 1;

                $display(
                    "FAIL edge count=%0d expected=%0d",
                    count,
                    expected
                );

            end else begin

                $display(
                    "PASS edge count=%0d",
                    count
                );

            end

        end
    endtask

    initial begin

        in_event = '0;

        // =====================================
        // TEST 1: First event
        // =====================================

        $display("\nTEST 1: First event");

        reset_graph();

        send_event(1000, 300, 0);

        check_count(0);

        // =====================================
        // TEST 2: Same channel
        // =====================================

        $display("\nTEST 2: Same channel");

        send_event(2000, 300, 0);

        check_edge(0, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 3: Negative neighbour offset
        // =====================================

        $display("\nTEST 3: Negative offset");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(2000, 310, 0);

        check_edge(20, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 4: Positive neighbour offset
        // =====================================

        $display("\nTEST 4: Positive offset");

        reset_graph();

        send_event(1000, 310, 0);
        send_event(2000, 300, 0);

        check_edge(1, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 5: Exact temporal boundary
        // =====================================

        $display("\nTEST 5: Temporal boundary");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(21000, 310, 0);

        check_edge(20, 1, 20000);
        check_count(1);

        // =====================================
        // TEST 6: Outside temporal radius
        // =====================================

        $display("\nTEST 6: Outside temporal radius");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(21001, 310, 0);

        check_edge(20, 0, 0);
        check_count(0);

        // =====================================
        // TEST 7: Exact channel boundary
        // =====================================

        $display("\nTEST 7: Channel boundary");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(2000, 400, 0);

        check_edge(11, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 8: Outside channel radius
        // =====================================

        $display("\nTEST 8: Outside channel radius");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(2000, 410, 0);

        check_count(0);

        // =====================================
        // TEST 9: Multiple neighbours
        // =====================================

        $display("\nTEST 9: Multiple neighbours");

        reset_graph();

        send_event(1000, 290, 0);
        send_event(2000, 310, 0);
        send_event(3000, 300, 0);

        check_edge(20, 1, 2000);
        check_edge(1, 1, 1000);
        check_count(2);

        // =====================================
        // TEST 10: Zero timestamp
        // =====================================

        $display("\nTEST 10: Zero timestamp");

        reset_graph();

        send_event(0, 300, 0);
        send_event(1000, 310, 0);

        check_edge(20, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 11: Lower channel boundary
        // =====================================

        $display("\nTEST 11: Lower channel boundary");

        reset_graph();

        send_event(1000, 0, 0);
        send_event(2000, 10, 0);

        check_edge(20, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 12: Upper channel boundary
        // =====================================

        $display("\nTEST 12: Upper channel boundary");

        reset_graph();

        send_event(1000, 689, 0);
        send_event(2000, 699, 0);

        check_edge(20, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 13: Latest event replacement
        // =====================================

        $display("\nTEST 13: Latest event replacement");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(2000, 300, 0);
        send_event(3000, 310, 0);

        check_edge(20, 1, 1000);
        check_count(1);

        // =====================================
        // TEST 14: Equal timestamps
        // =====================================

        $display("\nTEST 14: Equal timestamps");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(1000, 310, 0);

        check_edge(20, 1, 0);
        check_count(1);

        // =====================================
        // TEST 15: Sample context clearing
        // =====================================

        $display("\nTEST 15: Sample context clearing");

        reset_graph();

        send_event(1000, 300, 0);
        send_event(2000, 310, 1);

        check_count(1);

        // New sample without hardware reset
        send_event(3000, 300, 0);

        check_count(0);

        // =====================================
        // TEST 16: All 21 neighbours
        // =====================================

        $display("\nTEST 16: All 21 neighbours");

        reset_graph();

        for (integer i = -10; i <= 10; i++) begin

            send_event(1000, 300 + i*10, 0);

        end

        send_event(2000, 300, 0);

        check_count(21);

        for (integer i = 0; i < MAX_EDGES; i++) begin

            check_edge(i, 1, 1000);

        end

        // =====================================
        // Final results
        // =====================================

        $display("\n================================");
        $display("TOTAL CHECKS : %0d", tests);
        $display("ERRORS       : %0d", errors);

        if (errors == 0)
            $display("ALL EDGE GENERATOR TESTS PASSED");
        else
            $fatal(1, "EDGE GENERATOR TEST FAILED");

        $display("================================");

//        $finish;

    end

    // Prevent infinite simulation
    initial begin

        #1000000;

        $fatal(1, "Simulation timeout");

    end

endmodule
