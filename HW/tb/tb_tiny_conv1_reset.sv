`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_conv1_reset;
  logic clk=0, reset=1; always #5 clk=~clk;
  event_type in_event, out_event;
  edge_type [MAX_EDGES-1:0] in_edges, out_edges;
  logic [15:0] tf, ff;
  logic ready, busy;
  logic [7:0] out_features[0:7];
  logic [63:0] expected[0:28];
  integer checks=0;
  convolution_tiny_conv1 #(.WEIGHTS_PATH("../../../mem_tiny/conv_1_weights.mem")) dut(
    .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.t_feature(tf),.f_feature(ff),
    .ready(ready),.busy(busy),.out_event(out_event),.out_edges(out_edges),.out_features(out_features));
  task automatic send_first;
    while(!ready) @(negedge clk);
    in_event='0; in_event.valid=1; in_event.t=1000; in_event.f=200;
    in_edges='0; tf=0; ff=0;
    @(negedge clk); in_event='0;
  endtask
  initial begin
    $readmemh("../directed/integer.mem",expected);
    in_event='0; in_edges='0; tf=0; ff=0;
    repeat(2) @(negedge clk); reset=0;
    @(negedge clk); if (!ready || busy || out_event.valid) $fatal(1,"idle handshake"); checks++;
    // Reset during active transaction must cancel it.
    send_first();
    if(ready || !busy) $fatal(1,"active handshake"); checks++;
    repeat(5) @(negedge clk); reset=1;
    @(negedge clk); reset=0;
    repeat(60) begin @(negedge clk); if(out_event.valid) $fatal(1,"aborted event escaped reset"); end
    checks++;
    if(!ready || busy) $fatal(1,"not idle after reset"); checks++;
    send_first();
    while(!out_event.valid) @(negedge clk);
    for(int i=0;i<8;i++) begin checks++; if(out_features[i] !== expected[0][8*i +: 8]) $fatal(1,"post-reset output channel=%0d",i); end
    @(negedge clk); reset=1;
    @(negedge clk); reset=0;
    @(negedge clk); if(!ready || busy || out_event.valid) $fatal(1,"idle reset"); checks++;
    $display("RESET HANDSHAKE PASSED checks=%0d",checks); $finish;
  end
  initial begin #100000; $fatal(1,"timeout"); end
endmodule
