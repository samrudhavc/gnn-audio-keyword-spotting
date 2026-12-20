`timescale 1ns / 1ps

import graph_pkg::*;

module tb_generate_graph_tiny;

    logic clk = 0;
    logic reset = 1;
    logic ready;
    logic busy;

    event_type in_event;
    event_type out_event;

    edge_type [MAX_EDGES-1:0] out_edges;

    logic [15:0] t_feature;
    logic [15:0] f_feature;

    integer tests = 0;
    integer errors = 0;
    integer transactions = 0;
    integer cycle_count = 0;

    logic [15:0] time_reference [0:20000];
    logic [15:0] channel_reference [0:100];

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

    task automatic reset_graph;
        begin
            @(negedge clk);
            reset = 1;
            in_event = '0;

            repeat (4) @(negedge clk);

            reset = 0;
            @(negedge clk);
        end
    endtask

    task automatic check_result(
        input logic condition,
        input integer check_id
    );
        begin
            tests = tests + 1;

            if (condition !== 1'b1) begin
                errors = errors + 1;

                $display(
                    "FAIL event=%0d check=%0d",
                    transactions,
                    check_id
                );
            end
        end
    endtask

    task automatic send_event(
        input integer timestamp,
        input integer channel,
        input logic last_event,
        input integer expected_edges,
        input integer expected_mean_t,
        input integer expected_mean_f
    );

        integer timeout;
        integer connected_count;
        integer start_cycle;

        event_type saved_event;

        begin

            @(negedge clk);

            timeout = 0;

            while (ready !== 1'b1) begin
                @(negedge clk);
                timeout = timeout + 1;

                if (timeout > 200)
                    $fatal(1, "Ready timeout");
            end

            in_event.t = timestamp;
            in_event.f = channel;
            in_event.is_last = last_event;
            in_event.valid = 1;

            saved_event = in_event;
            start_cycle = cycle_count;

            transactions = transactions + 1;

            @(negedge clk);
            in_event = '0;

            check_result(ready === 1'b0, 1);

            timeout = 0;

            while (out_event.valid !== 1'b1) begin
                @(negedge clk);
                timeout = timeout + 1;

                if (timeout > 200)
                    $fatal(1, "Output timeout");
            end

            connected_count = 0;

            for (int i = 0; i < MAX_EDGES; i++) begin
                if (out_edges[i].is_connected)
                    connected_count =
                        connected_count + 1;
            end

            check_result(
                connected_count == expected_edges,
                2
            );

            check_result(
                t_feature ===
                time_reference[expected_mean_t],
                3
            );

            check_result(
                f_feature ===
                channel_reference[expected_mean_f],
                4
            );

            check_result(
                out_event === saved_event,
                5
            );

            $display(
                "EVENT %0d: t=%0d f=%0d edges=%0d tf=%h ff=%h cycles=%0d",
                transactions,
                timestamp,
                channel,
                connected_count,
                t_feature,
                f_feature,
                cycle_count-start_cycle
            );

            @(negedge clk);

            check_result(
                out_event.valid === 1'b0,
                6
            );

            check_result(
                ready === 1'b1,
                7
            );

        end
    endtask

    initial begin

        in_event = '0;

        $readmemh(
            "tiny_time_reference.mem",
            time_reference
        );

        $readmemh(
            "tiny_channel_reference.mem",
            channel_reference
        );

        if (
            time_reference[0] !== 16'h0000 ||
            time_reference[20000] !== 16'hFFFF ||
            channel_reference[0] !== 16'h0000 ||
            channel_reference[100] !== 16'hFFFF
        )
            $fatal(1, "Reference loading failed");

        // TEST 1: Single event

        $display("TEST 1: SINGLE EVENT");
        reset_graph();

        send_event(1000, 300, 1, 0, 0, 0);

        // TEST 2: Same channel

        $display("TEST 2: SAME CHANNEL");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(2000, 300, 1, 1, 1000, 0);

        // TEST 3: Negative offset

        $display("TEST 3: NEGATIVE OFFSET");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(2000, 310, 1, 1, 1000, 10);

        // TEST 4: Positive offset

        $display("TEST 4: POSITIVE OFFSET");
        reset_graph();

        send_event(1000, 310, 0, 0, 0, 0);
        send_event(2000, 300, 1, 1, 1000, 10);

        // TEST 5: Multiple neighbours

        $display("TEST 5: MULTIPLE NEIGHBOURS");
        reset_graph();

        send_event(1000, 290, 0, 0, 0, 0);
        send_event(2000, 310, 0, 1, 1000, 20);
        send_event(3000, 300, 1, 2, 1500, 10);

        // TEST 6: Temporal boundary

        $display("TEST 6: TEMPORAL BOUNDARY");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(21000, 310, 1, 1, 20000, 10);

        // TEST 7: Outside temporal radius

        $display("TEST 7: OUTSIDE TIME RADIUS");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(21001, 310, 1, 0, 0, 0);

        // TEST 8: Channel boundary

        $display("TEST 8: CHANNEL BOUNDARY");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(2000, 400, 1, 1, 1000, 100);

        // TEST 9: Outside channel radius

        $display("TEST 9: OUTSIDE CHANNEL RADIUS");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(2000, 410, 1, 0, 0, 0);

        // TEST 10: Zero timestamp

        $display("TEST 10: ZERO TIMESTAMP");
        reset_graph();

        send_event(0, 300, 0, 0, 0, 0);
        send_event(1000, 310, 1, 1, 1000, 10);

        // TEST 11: Latest event replacement

        $display("TEST 11: LATEST EVENT");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(2000, 300, 0, 1, 1000, 0);
        send_event(3000, 310, 1, 1, 1000, 10);

        // TEST 12: Sample context clearing

        $display("TEST 12: SAMPLE CONTEXT CLEAR");
        reset_graph();

        send_event(1000, 300, 0, 0, 0, 0);
        send_event(2000, 310, 1, 1, 1000, 10);
        send_event(3000, 300, 1, 0, 0, 0);

        $display("");
        $display("================================");
        $display("TINY GRAPH GENERATOR VERIFICATION");
        $display("================================");
        $display("TRANSACTIONS : %0d", transactions);
        $display("TOTAL CHECKS : %0d", tests);
        $display("ERRORS       : %0d", errors);

        if (errors == 0)
            $display("ALL GRAPH GENERATOR TESTS PASSED");
        else
            $fatal(1, "GRAPH GENERATOR TEST FAILED");

        $display("================================");

//        $finish;

    end

    initial begin
        #1000000;
        $fatal(1, "Global simulation timeout");
    end

endmodule