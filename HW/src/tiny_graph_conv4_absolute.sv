`timescale 1ns/1ps
import graph_pkg::*;
module tiny_graph_conv4_absolute #(
    parameter string CONV1_WEIGHTS="conv_1_weights.mem",
    parameter string CONV2_WEIGHTS="conv_2_weights.mem",
    parameter string CONV3_WEIGHTS="conv_3_weights.mem",
    parameter string CONV4_WEIGHTS="conv_4_weights.mem"
)(
    input logic clk,reset,
    input event_type in_event,
    output logic ready,busy,
    output event_type conv1_event,conv2_event,conv3_event,
    output logic [7:0] conv1_features[0:7],conv2_features[0:15],conv3_features[0:31],
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [7:0] out_features[0:63]
);
    event_type input_gated;
    edge_type [MAX_EDGES-1:0] edges3;
    logic ready3,busy3,ready4,busy4,outstanding;
    assign ready=!reset && !outstanding && ready3 && ready4;
    assign busy=!ready;
    always_comb begin input_gated=in_event; input_gated.valid=in_event.valid && ready; end
    tiny_graph_conv3_absolute #(.CONV1_WEIGHTS(CONV1_WEIGHTS),.CONV2_WEIGHTS(CONV2_WEIGHTS),.CONV3_WEIGHTS(CONV3_WEIGHTS)) first3(
        .clk(clk),.reset(reset),.in_event(input_gated),.ready(ready3),.busy(busy3),
        .conv1_event(conv1_event),.conv2_event(conv2_event),.conv1_features(conv1_features),
        .conv2_features(conv2_features),.out_event(conv3_event),.out_edges(edges3),
        .out_features(conv3_features));
    convolution_tiny_int8 #(.INPUT_FEATURES(32),.OUTPUT_FEATURES(64),
        .INPUT_ZERO(135),.WEIGHT_ZERO(119),.OUTPUT_ZERO(118),
        .INPUT_SCALE_Q32(263328320),.MULTIPLIER_Q32(48936452),
        .WEIGHTS_PATH(CONV4_WEIGHTS)) conv4(
        .clk(clk),.reset(reset),.in_event(conv3_event),.in_edges(edges3),
        .in_features(conv3_features),.ready(ready4),.busy(busy4),
        .out_event(out_event),.out_edges(out_edges),.out_features(out_features));
    always_ff @(posedge clk) begin
        if(reset) outstanding<=0;
        else begin if(in_event.valid && ready) outstanding<=1; if(out_event.valid) outstanding<=0; end
    end
    // synthesis translate_off
    always @(posedge clk) if(!reset) begin
        if(conv3_event.valid && !ready4) $fatal(1,"absolute Conv4 receiver busy");
        if(out_event.valid && !outstanding) $fatal(1,"unexpected absolute Conv4 output");
    end
    // synthesis translate_on
endmodule
