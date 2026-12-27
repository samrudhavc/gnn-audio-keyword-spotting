`timescale 1ns / 1ps
import graph_pkg::*;

// Absolute-feature variant. Edges and their 21-slot ordering are produced by
// the unchanged verified edges_gen_tiny implementation.
module generate_graph_tiny_absolute (
    input logic clk,
    input logic reset,
    input event_type in_event,
    output logic ready,
    output logic busy,
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [15:0] t_feature,
    output logic [15:0] f_feature
);
    logic edge_busy, feature_busy, transaction_active;
    event_type accepted_event, edge_event;
    edge_type [MAX_EDGES-1:0] generated_edges;

    assign ready = !reset && !transaction_active && !edge_busy && !feature_busy;
    assign busy = !ready;
    always_comb begin
        accepted_event = in_event;
        accepted_event.valid = in_event.valid && ready;
    end

    always_ff @(posedge clk) begin
        if (reset) transaction_active <= 1'b0;
        else if (in_event.valid && ready) transaction_active <= 1'b1;
        else if (out_event.valid) transaction_active <= 1'b0;
    end

    edges_gen_tiny u_edges_gen (
        .clk(clk), .reset(reset), .in_event(accepted_event),
        .out_event(edge_event), .out_edges(generated_edges), .busy(edge_busy)
    );
    feature_gen_tiny_absolute u_feature_gen (
        .clk(clk), .reset(reset), .in_event(edge_event), .in_edges(generated_edges),
        .out_event(out_event), .out_edges(out_edges),
        .t_feature(t_feature), .f_feature(f_feature), .busy(feature_busy)
    );

    // synthesis translate_off
    always @(posedge clk) if (!reset) begin
        if (edge_event.valid && feature_busy)
            $fatal(1, "absolute graph generator: feature stage busy");
        if (out_event.valid && !transaction_active)
            $fatal(1, "absolute graph generator: unexpected output");
    end
    // synthesis translate_on
endmodule
