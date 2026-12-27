`timescale 1ns/1ps
import graph_pkg::*;

// Absolute graph-feature frontend, unchanged Conv1-Conv4 arithmetic, same pool.
module tiny_graph_pool_absolute #(
    parameter string CONV1_WEIGHTS="conv_1_weights.mem",
    parameter string CONV2_WEIGHTS="conv_2_weights.mem",
    parameter string CONV3_WEIGHTS="conv_3_weights.mem",
    parameter string CONV4_WEIGHTS="conv_4_weights.mem",
    parameter int MAX_EVENTS=16384
)(
    input logic clk,reset,
    input event_type in_event,
    output logic ready,busy,
    output event_type conv4_event,
    output logic [7:0] conv4_features[0:63],
    output logic pooled_valid,
    input logic pooled_ready,
    output logic pooled_error,
    output logic [7:0] pooled_features[0:63]
);
    event_type gated_event,e1,e2,e3;
    edge_type [MAX_EDGES-1:0] conv4_edges;
    logic [7:0] f1[0:7],f2[0:15],f3[0:31];
    logic conv_ready,conv_busy,pool_ready;
    assign ready=!reset && conv_ready && pool_ready;
    assign busy=!ready;
    always_comb begin gated_event=in_event; gated_event.valid=in_event.valid && ready; end
    tiny_graph_conv4_absolute #(.CONV1_WEIGHTS(CONV1_WEIGHTS),.CONV2_WEIGHTS(CONV2_WEIGHTS),
        .CONV3_WEIGHTS(CONV3_WEIGHTS),.CONV4_WEIGHTS(CONV4_WEIGHTS)) graph_conv4(
        .clk(clk),.reset(reset),.in_event(gated_event),.ready(conv_ready),.busy(conv_busy),
        .conv1_event(e1),.conv2_event(e2),.conv3_event(e3),.conv1_features(f1),
        .conv2_features(f2),.conv3_features(f3),.out_event(conv4_event),
        .out_edges(conv4_edges),.out_features(conv4_features));
    tiny_mean_pool #(.MAX_EVENTS(MAX_EVENTS)) pool(
        .clk(clk),.reset(reset),.in_valid(conv4_event.valid),.in_last(conv4_event.is_last),
        .in_features(conv4_features),.in_ready(pool_ready),.out_valid(pooled_valid),
        .out_ready(pooled_ready),.out_error(pooled_error),.out_features(pooled_features));
    // synthesis translate_off
    always @(posedge clk) if(!reset && conv4_event.valid && !pool_ready)
        $fatal(1,"pool cannot accept non-stallable absolute Conv4 output");
    // synthesis translate_on
endmodule
