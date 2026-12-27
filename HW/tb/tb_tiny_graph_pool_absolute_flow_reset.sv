`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_graph_pool_absolute_flow_reset;
  parameter string W1="../../../mem_tiny/conv_1_weights.mem",W2="../../../mem_tiny/conv_2_weights.mem",W3="../../../mem_tiny/conv_3_weights.mem",W4="../../../mem_tiny/conv_4_weights.mem";
  logic clk=0,reset=1; always #5 clk=~clk;
  event_type in_event,conv4_event;
  logic ready,busy,pooled_valid,pooled_ready,pooled_error;
  logic [7:0] conv4_features[0:63],pooled_features[0:63];
  logic [31:0] events[0:3]; logic [511:0] expected[0:3];
  string base,refs,poolref,path;
  integer checks=0,errors=0,accepted=0,outputs=0;
  tiny_graph_pool_absolute #(.CONV1_WEIGHTS(W1),.CONV2_WEIGHTS(W2),.CONV3_WEIGHTS(W3),.CONV4_WEIGHTS(W4)) dut(
    .clk(clk),.reset(reset),.in_event(in_event),.ready(ready),.busy(busy),.conv4_event(conv4_event),.conv4_features(conv4_features),
    .pooled_valid(pooled_valid),.pooled_ready(pooled_ready),.pooled_error(pooled_error),.pooled_features(pooled_features));
  task automatic reset_now;
    @(negedge clk); reset=1; in_event='0; pooled_ready=0;
    repeat(3) @(negedge clk); reset=0;
    repeat(2) @(negedge clk);
    checks++; if(pooled_valid || conv4_event.valid) errors++;
  endtask
  task automatic send_first;
    event_type e;
    e=event_type'(events[0]); e.is_last=1;
    while(!ready) @(negedge clk);
    in_event=e; in_event.valid=1;
    @(posedge clk); if(ready) accepted++;
    @(negedge clk); in_event='0;
  endtask
  task automatic wait_pool;
    integer timeout;
    timeout=0;
    while(!pooled_valid && timeout<10000) begin @(negedge clk); timeout++; end
    checks++; if(!pooled_valid || pooled_error) begin errors++; $display("wait_pool invalid=%0d error=%0d",pooled_valid,pooled_error); end
  endtask
  task automatic compare_first;
    for(int c=0;c<64;c++) begin checks++; if(pooled_features[c] !== expected[0][8*c +: 8]) begin errors++; $display("pool mismatch c=%0d got=%0d expected=%0d",c,pooled_features[c],expected[0][8*c +: 8]); end end
  endtask
  initial begin
    event_type next_evt;
    if(!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",refs)||!$value$plusargs("POOL=%s",poolref)) $fatal(1,"missing BASE/REFS/POOL");
    path={base,"/events.mem"}; $readmemh(path,events,0,3);
    path={refs,"/conv4.mem"}; $readmemh(path,expected,0,3);
    path={poolref,"/pooled.mem"}; $readmemh(path,expected,0,0);
    in_event='0; pooled_ready=0; repeat(3) @(negedge clk); reset=0;
    // Reset while the graph and convolution stages are busy.
    send_first(); repeat(5) @(negedge clk); checks++; if(ready) begin errors++; $display("reset-in-conv check found ready high"); end reset_now();
    // Reset after Conv4 produces its non-stallable pulse and pool starts division.
    send_first();
    while(!conv4_event.valid) @(negedge clk);
    @(posedge clk); @(negedge clk);
    checks++; if(dut.pool.state != 1) begin errors++; $display("pool was not dividing: state=%0d",dut.pool.state); end
    reset_now();
    // The pending result blocks the next event until the consumer accepts it.
    send_first(); wait_pool(); compare_first(); outputs++;
    next_evt=event_type'(events[0]); next_evt.is_last=1;
    in_event=next_evt; in_event.valid=1;
    repeat(12) begin
      @(negedge clk); checks++;
      if(ready || !pooled_valid || conv4_event.valid) begin errors++; $display("hold protocol ready=%0d pool_valid=%0d conv_valid=%0d",ready,pooled_valid,conv4_event.valid); end
      for(int c=0;c<64;c++) if(pooled_features[c] !== expected[0][8*c +: 8]) errors++;
    end
    pooled_ready=1;
    while(!ready) @(negedge clk);
    @(posedge clk); if(ready) accepted++; else errors++;
    @(negedge clk); in_event='0; pooled_ready=0;
    wait_pool(); compare_first(); outputs++;
    checks+=2; if(accepted!=4 || outputs!=2) begin errors++; $display("counts accepted=%0d outputs=%0d",accepted,outputs); end
    $display("ABSOLUTE_POOL_FLOW_RESET accepted=%0d outputs=%0d checks=%0d errors=%0d",accepted,outputs,checks,errors);
    if(errors) $fatal(1,"ABSOLUTE_POOL_FLOW_RESET FAIL"); $finish;
  end
  initial begin #100000000; $fatal(1,"watchdog"); end
endmodule
