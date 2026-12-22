`timescale 1ns/1ps
import graph_pkg::*;

module tb_tiny_graph_conv1_reset;
  logic clk=0, reset=1;
  always #5 clk=~clk;
  event_type in_event, out_event;
  edge_type [MAX_EDGES-1:0] out_edges;
  logic ready, busy;
  logic [15:0] out_t_feature, out_f_feature;
  logic [7:0] out_features[0:7];
  logic [31:0] events[0:31], features[0:31];
  logic [356:0] edges[0:31];
  logic [63:0] expected[0:31];
  integer checks=0, errors=0;
  tiny_graph_conv1 #(.WEIGHTS_PATH("../../../mem_tiny/conv_1_weights.mem")) dut (
    .clk(clk), .reset(reset), .in_event(in_event), .ready(ready), .busy(busy),
    .out_event(out_event), .out_edges(out_edges), .out_t_feature(out_t_feature),
    .out_f_feature(out_f_feature), .out_features(out_features));

  task automatic send(input integer index);
    while (!ready) @(negedge clk);
    in_event=events[index];
    @(negedge clk); in_event='0;
  endtask

  task automatic check_first;
    integer wait_cycles;
    send(0); wait_cycles=0;
    while (!out_event.valid && wait_cycles<200) begin
      @(negedge clk); wait_cycles++;
    end
    checks++;
    if (!out_event.valid) $fatal(1,"output timeout");
    checks+=3;
    if(out_event !== event_type'(events[0])) errors++;
    if(out_edges !== edges[0]) errors++;
    if({out_t_feature,out_f_feature} !== features[0]) errors++;
    for(int c=0;c<8;c++) begin
      checks++;
      if(out_features[c] !== expected[0][8*c +: 8]) begin
        errors++; $display("first output mismatch channel=%0d",c);
      end
    end
    @(negedge clk);
  endtask

  task automatic abort_and_check(input integer wait_before_reset);
    // Seed both contexts with a valid non-last event, then abort its successor.
    check_first(); send(1);
    repeat(wait_before_reset) @(negedge clk);
    checks++;
    if(ready || !busy) begin errors++; $display("not busy before reset"); end
    checks++;
    if ((wait_before_reset==5 && !dut.graph_busy) ||
        (wait_before_reset==80 && !dut.conv_busy)) begin
      errors++; $display("expected stage was not active");
    end
    reset=1; @(negedge clk); reset=0;
    repeat(130) begin
      @(negedge clk);
      checks++;
      if(out_event.valid) begin errors++; $display("aborted output escaped reset"); end
    end
    checks++;
    if(!ready || busy) begin errors++; $display("not ready after reset"); end
    // Same channel as the seed: any stale graph or Conv1 context changes result.
    check_first();
    reset=1; @(negedge clk); reset=0; @(negedge clk);
  endtask

  initial begin
    $readmemh("../integrated_directed/events.mem",events);
    $readmemh("../integrated_directed/edges.mem",edges);
    $readmemh("../integrated_directed/features.mem",features);
    $readmemh("../integrated_directed/integer.mem",expected);
    in_event='0; repeat(3) @(negedge clk); reset=0;
    abort_and_check(5);  // graph processing
    abort_and_check(80); // Conv1 processing
    $display("INTEGRATED RESET checks=%0d errors=%0d",checks,errors);
    if(errors) $fatal(1,"integrated reset failed");
    $finish;
  end
  initial begin #100000; $fatal(1,"timeout"); end
endmodule
