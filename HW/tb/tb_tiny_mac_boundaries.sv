`timescale 1ns/1ps
module tb_tiny_mac_boundaries;
  logic clk=0, reset=1, valid=0, out_valid;
  always #5 clk=~clk;
  logic signed [16:0] f[3:0], w[3:0];
  logic signed [31:0] bias;
  logic [7:0] out;
  integer checks=0;
  vector_multiplication_tiny dut(.clk(clk),.reset(reset),.in_valid(valid),.feature_matrix(f),.weight_matrix(w),.bias(bias),.output_matrix(out),.out_valid(out_valid));
  task automatic check(input logic [7:0] expected);
    @(negedge clk); valid=1;
    @(posedge clk); #1;
    checks++;
    if (!out_valid || out !== expected) $fatal(1,"MAC boundary expected=%0d got=%0d",expected,out);
    @(negedge clk); valid=0;
  endtask
  initial begin
    for (int i=0;i<4;i++) begin f[i]=0; w[i]=0; end
    bias=0; repeat(2) @(negedge clk); reset=0;
    check(123);
    // Accumulator +2^31 => +114.5, ties to even 114.
    f[0]=65535; w[0]=32768; bias=32768; check(237);
    // Accumulator -2^31 => -114.5, ties to even -114.
    f[0]=0; w[0]=0; bias=32'sh80000000; check(9);
    bias=0; for (int i=0;i<4;i++) begin f[i]=65535; w[i]=65535; end
    check(255);
    for (int i=0;i<4;i++) w[i]=-65536;
    check(0);
    $display("MAC BOUNDARIES PASSED checks=%0d",checks); $finish;
  end
endmodule
