`timescale 1ns / 1ps
import graph_pkg::*;

// Absolute graph-feature frontend feeding the verified Conv1 arithmetic.
module tiny_graph_conv1_absolute #(
    parameter string WEIGHTS_PATH = "conv_1_weights.mem"
) (
    input logic clk, reset,
    input event_type in_event,
    output logic ready, busy,
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [15:0] out_t_feature, out_f_feature,
    output logic [7:0] out_features [0:7]
);
    event_type graph_input, graph_event;
    edge_type [MAX_EDGES-1:0] graph_edges;
    logic graph_ready, graph_busy, conv_ready, conv_busy;
    logic [15:0] graph_t_feature, graph_f_feature;
    logic outstanding;

    assign ready = !reset && !outstanding && graph_ready && conv_ready;
    assign busy = !ready;
    always_comb begin
        graph_input = in_event;
        graph_input.valid = in_event.valid && ready;
    end

    generate_graph_tiny_absolute graph (
        .clk(clk), .reset(reset), .in_event(graph_input),
        .ready(graph_ready), .busy(graph_busy), .out_event(graph_event),
        .out_edges(graph_edges), .t_feature(graph_t_feature),
        .f_feature(graph_f_feature)
    );
    convolution_tiny_conv1 #(.WEIGHTS_PATH(WEIGHTS_PATH)) conv1 (
        .clk(clk), .reset(reset), .in_event(graph_event), .in_edges(graph_edges),
        .t_feature(graph_t_feature), .f_feature(graph_f_feature),
        .ready(conv_ready), .busy(conv_busy), .out_event(out_event),
        .out_edges(out_edges), .out_features(out_features)
    );

    always_ff @(posedge clk) begin
        if (reset) begin
            outstanding <= 1'b0;
            out_t_feature <= '0;
            out_f_feature <= '0;
        end else begin
            if (in_event.valid && ready) outstanding <= 1'b1;
            if (out_event.valid) outstanding <= 1'b0;
            if (graph_event.valid) begin
                out_t_feature <= graph_t_feature;
                out_f_feature <= graph_f_feature;
            end
        end
    end

    // synthesis translate_off
    always @(posedge clk) if (!reset) begin
        if (graph_event.valid && !conv_ready)
            $fatal(1, "absolute Conv1 cannot accept graph output");
        if (out_event.valid && !outstanding)
            $fatal(1, "unexpected absolute Conv1 output");
    end
    // synthesis translate_on
endmodule
