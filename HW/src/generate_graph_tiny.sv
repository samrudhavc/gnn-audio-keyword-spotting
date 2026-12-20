
`timescale 1ns / 1ps

import graph_pkg::*;

module generate_graph_tiny (

    input logic clk,
    input logic reset,

    // Input event interface

    input event_type in_event,

    output logic ready,
    output logic busy,

    // Output graph interface

    output event_type out_event,

    output edge_type [MAX_EDGES-1:0]
        out_edges,

    output logic [15:0] t_feature,
    output logic [15:0] f_feature

);

    // =========================================
    // Internal handshake signals
    // =========================================

    logic edge_busy;
    logic feature_busy;

    logic transaction_active;

    event_type accepted_event;

    event_type edge_event;

    edge_type [MAX_EDGES-1:0]
        generated_edges;

    // =========================================
    // Input handshake
    //
    // Only one transaction is allowed in
    // the complete graph generator at a time.
    // =========================================

    assign ready =
        !reset &&
        !transaction_active &&
        !edge_busy &&
        !feature_busy;

    assign busy = !ready;

    always_comb begin

        accepted_event = in_event;

        accepted_event.valid =
            in_event.valid && ready;

    end

    // =========================================
    // Transaction controller
    // =========================================

    always_ff @(posedge clk) begin

        if (reset) begin

            transaction_active <= 1'b0;

        end else begin

            if (in_event.valid && ready)

                transaction_active <= 1'b1;

            else if (out_event.valid)

                transaction_active <= 1'b0;

        end

    end

    // =========================================
    // Stage 1: Edge generation
    // =========================================

    edges_gen_tiny u_edges_gen (

        .clk(clk),
        .reset(reset),

        .in_event(accepted_event),

        .out_event(edge_event),
        .out_edges(generated_edges),

        .busy(edge_busy)

    );

    // =========================================
    // Stage 2: Feature generation
    // =========================================

    feature_gen_tiny u_feature_gen (

        .clk(clk),
        .reset(reset),

        .in_event(edge_event),
        .in_edges(generated_edges),

        .out_event(out_event),
        .out_edges(out_edges),

        .t_feature(t_feature),
        .f_feature(f_feature),

        .busy(feature_busy)

    );

    // =========================================
    // Simulation safety checks
    // =========================================

    // synthesis translate_off

    always @(posedge clk) begin

        if (!reset) begin

            if (edge_event.valid && feature_busy)

                $fatal(
                    1,
                    "Graph generator: Feature stage busy"
                );

            if (out_event.valid &&
                !transaction_active)

                $fatal(
                    1,
                    "Graph generator: Unexpected output"
                );

        end

    end

    // synthesis translate_on

endmodule

