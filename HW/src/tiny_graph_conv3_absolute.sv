`timescale 1ns/1ps
import graph_pkg::*;
module tiny_graph_conv3_absolute #(
    parameter string CONV1_WEIGHTS="conv_1_weights.mem",
    parameter string CONV2_WEIGHTS="conv_2_weights.mem",
    parameter string CONV3_WEIGHTS="conv_3_weights.mem"
)(
    input logic clk,reset,
    input event_type in_event,
    output logic ready,busy,
    output event_type conv1_event,conv2_event,
    output logic [7:0] conv1_features[0:7],conv2_features[0:15],
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [7:0] out_features[0:31]
);
    event_type input_gated;
    edge_type [MAX_EDGES-1:0] edges2;
    logic ready2,busy2,ready3,busy3,outstanding;
    assign ready=!reset && !outstanding && ready2 && ready3;
    assign busy=!ready;
    always_comb begin input_gated=in_event; input_gated.valid=in_event.valid && ready; end
    tiny_graph_conv2_absolute #(.CONV1_WEIGHTS(CONV1_WEIGHTS),.CONV2_WEIGHTS(CONV2_WEIGHTS)) first2(
        .clk(clk),.reset(reset),.in_event(input_gated),.ready(ready2),.busy(busy2),
        .conv1_event(conv1_event),.conv1_features(conv1_features),
        .out_event(conv2_event),.out_edges(edges2),.out_features(conv2_features));
    convolution_tiny_int8 #(.INPUT_FEATURES(16),.OUTPUT_FEATURES(32),
        .INPUT_ZERO(147),.WEIGHT_ZERO(114),.OUTPUT_ZERO(135),
        .INPUT_SCALE_Q32(302987200),.MULTIPLIER_Q32(45890364),
        .WEIGHTS_PATH(CONV3_WEIGHTS)) conv3(
        .clk(clk),.reset(reset),.in_event(conv2_event),.in_edges(edges2),
        .in_features(conv2_features),.ready(ready3),.busy(busy3),
        .out_event(out_event),.out_edges(out_edges),.out_features(out_features));
    always_ff @(posedge clk) begin
        if(reset) outstanding<=0;
        else begin if(in_event.valid && ready) outstanding<=1; if(out_event.valid) outstanding<=0; end
    end
    // synthesis translate_off
    always @(posedge clk) if(!reset) begin
        if(conv2_event.valid && !ready3) $fatal(1,"absolute Conv3 receiver busy");
        if(out_event.valid && !outstanding) $fatal(1,"unexpected absolute Conv3 output");
    end
    // synthesis translate_on
endmodule
