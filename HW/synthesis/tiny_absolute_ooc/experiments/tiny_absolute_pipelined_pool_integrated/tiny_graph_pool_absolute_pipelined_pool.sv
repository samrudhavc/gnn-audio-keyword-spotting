`timescale 1ns/1ps
import graph_pkg::*;

// Isolated live cascade: golden absolute graph frontend and Conv1, generalized
// BRAM-context Conv2/3/4, then the unchanged mean pool.
module tiny_graph_pool_absolute_pipelined_pool #(
    parameter string CONV1_WEIGHTS="conv_1_weights.mem",
    parameter string CONV2_WEIGHTS="conv_2_weights.mem",
    parameter string CONV3_WEIGHTS="conv_3_weights.mem",
    parameter string CONV4_WEIGHTS="conv_4_weights.mem",
    parameter int MAX_EVENTS=16384
)(
    input logic clk, reset,
    input event_type in_event,
    output logic ready, busy,
    output event_type conv1_event, conv2_event, conv3_event, conv4_event,
    output edge_type [MAX_EDGES-1:0] conv1_edges, conv2_edges, conv3_edges, conv4_edges,
    output logic [7:0] conv1_features [0:7],
    output logic [7:0] conv2_features [0:15],
    output logic [7:0] conv3_features [0:31],
    output logic [7:0] conv4_features [0:63],
    output logic pooled_valid,
    input logic pooled_ready,
    output logic pooled_error,
    output logic [7:0] pooled_features [0:63]
);
    event_type gated_event;
    logic ready1, ready2, ready3, ready4, pool_ready;
    logic busy1, busy2, busy3, busy4, outstanding;

    assign ready = !reset && !outstanding && ready1 && ready2 && ready3 && ready4 && pool_ready;
    assign busy = !ready;
    always_comb begin
        gated_event = in_event;
        gated_event.valid = in_event.valid && ready;
    end

    tiny_graph_conv1_absolute #(.WEIGHTS_PATH(CONV1_WEIGHTS)) conv1_stage (
        .clk(clk), .reset(reset), .in_event(gated_event), .ready(ready1), .busy(busy1),
        .out_event(conv1_event), .out_edges(conv1_edges), .out_t_feature(), .out_f_feature(),
        .out_features(conv1_features)
    );

    convolution_tiny_int8_bram_pipelined #(
        .INPUT_FEATURES(8), .OUTPUT_FEATURES(16),
        .INPUT_ZERO(123), .WEIGHT_ZERO(131), .OUTPUT_ZERO(147),
        .INPUT_SCALE_Q32(261778656), .MULTIPLIER_Q32(62865412),
        .CONTEXT_DEPTH(700), .WEIGHTS_PATH(CONV2_WEIGHTS)
    ) conv2_stage (
        .clk(clk), .reset(reset), .in_event(conv1_event), .in_edges(conv1_edges),
        .in_features(conv1_features), .ready(ready2), .busy(busy2),
        .out_event(conv2_event), .out_edges(conv2_edges), .out_features(conv2_features)
    );

    convolution_tiny_int8_bram_pipelined #(
        .INPUT_FEATURES(16), .OUTPUT_FEATURES(32),
        .INPUT_ZERO(147), .WEIGHT_ZERO(114), .OUTPUT_ZERO(135),
        .INPUT_SCALE_Q32(302987200), .MULTIPLIER_Q32(45890364),
        .CONTEXT_DEPTH(700), .WEIGHTS_PATH(CONV3_WEIGHTS)
    ) conv3_stage (
        .clk(clk), .reset(reset), .in_event(conv2_event), .in_edges(conv2_edges),
        .in_features(conv2_features), .ready(ready3), .busy(busy3),
        .out_event(conv3_event), .out_edges(conv3_edges), .out_features(conv3_features)
    );

    convolution_tiny_int8_bram_pipelined #(
        .INPUT_FEATURES(32), .OUTPUT_FEATURES(64),
        .INPUT_ZERO(135), .WEIGHT_ZERO(119), .OUTPUT_ZERO(118),
        .INPUT_SCALE_Q32(263328320), .MULTIPLIER_Q32(48936452),
        .CONTEXT_DEPTH(700), .WEIGHTS_PATH(CONV4_WEIGHTS)
    ) conv4_stage (
        .clk(clk), .reset(reset), .in_event(conv3_event), .in_edges(conv3_edges),
        .in_features(conv3_features), .ready(ready4), .busy(busy4),
        .out_event(conv4_event), .out_edges(conv4_edges), .out_features(conv4_features)
    );

    tiny_mean_pool_pipelined #(.CHANNELS(64), .MAX_EVENTS(MAX_EVENTS), .COUNT_WIDTH(15), .SUM_WIDTH(22)) pool_stage (
        .clk(clk), .reset(reset), .in_valid(conv4_event.valid), .in_last(conv4_event.is_last),
        .in_features(conv4_features), .in_ready(pool_ready), .out_valid(pooled_valid),
        .out_ready(pooled_ready), .out_error(pooled_error), .out_features(pooled_features)
    );

    always_ff @(posedge clk) begin
        if (reset) outstanding <= 1'b0;
        else begin
            if (in_event.valid && ready) outstanding <= 1'b1;
            if (conv4_event.valid) outstanding <= 1'b0;
        end
    end

    // synthesis translate_off
    always @(posedge clk) if (!reset) begin
        if (conv1_event.valid && !ready2) $fatal(1, "pipelined cascade Conv2 receiver busy");
        if (conv2_event.valid && !ready3) $fatal(1, "pipelined cascade Conv3 receiver busy");
        if (conv3_event.valid && !ready4) $fatal(1, "pipelined cascade Conv4 receiver busy");
        if (conv4_event.valid && !pool_ready) $fatal(1, "pipelined cascade pool cannot accept Conv4 pulse");
    end
    // synthesis translate_on
endmodule
