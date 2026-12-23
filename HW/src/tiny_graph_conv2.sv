`timescale 1ns/1ps
import graph_pkg::*;
// Conservative single-outstanding-event graph -> Conv1 -> Conv2 wrapper.
module tiny_graph_conv2 #(
    parameter string CONV1_WEIGHTS="conv_1_weights.mem",
    parameter string CONV2_WEIGHTS="conv_2_weights.mem"
)(
    input logic clk,reset,
    input event_type in_event,
    output logic ready,busy,
    output event_type conv1_event,
    output logic [7:0] conv1_features[0:7],
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [7:0] out_features[0:15]
);
    event_type graph_input;
    edge_type [MAX_EDGES-1:0] edges1;
    logic ready1,busy1,ready2,busy2,outstanding;
    logic [15:0] unused_t,unused_f;
    assign ready=!reset && !outstanding && ready1 && ready2;
    assign busy=!ready;
    always_comb begin graph_input=in_event; graph_input.valid=in_event.valid && ready; end
    tiny_graph_conv1 #(.WEIGHTS_PATH(CONV1_WEIGHTS)) graph_conv1(
        .clk(clk),.reset(reset),.in_event(graph_input),.ready(ready1),.busy(busy1),
        .out_event(conv1_event),.out_edges(edges1),.out_t_feature(unused_t),.out_f_feature(unused_f),.out_features(conv1_features));
    convolution_tiny_int8 #(.WEIGHTS_PATH(CONV2_WEIGHTS)) conv2(
        .clk(clk),.reset(reset),.in_event(conv1_event),.in_edges(edges1),.in_features(conv1_features),
        .ready(ready2),.busy(busy2),.out_event(out_event),.out_edges(out_edges),.out_features(out_features));
    always_ff @(posedge clk) begin
        if(reset) outstanding<=0;
        else begin
            if(in_event.valid && ready) outstanding<=1;
            if(out_event.valid) outstanding<=0;
        end
    end
    // synthesis translate_off
    always @(posedge clk) if(!reset) begin
        if(conv1_event.valid && !ready2) $fatal(1,"Conv2 receiver busy");
        if(out_event.valid && !outstanding) $fatal(1,"Unexpected Conv2 output");
    end
    // synthesis translate_on
endmodule
