`timescale 1ns/1ps
module tb_tiny_mean_pool_sum_overflow;
  logic clk=0,reset=1,in_valid,in_last,in_ready,out_valid,out_ready,out_error;
  logic [7:0] in_features[0:63],out_features[0:63];
  integer errors=0,checks=0;
  always #5 clk=~clk;
  tiny_mean_pool #(.MAX_EVENTS(4),.COUNT_WIDTH(3),.SUM_WIDTH(8)) dut(
    .clk(clk),.reset(reset),.in_valid(in_valid),.in_last(in_last),.in_features(in_features),.in_ready(in_ready),
    .out_valid(out_valid),.out_ready(out_ready),.out_error(out_error),.out_features(out_features));
  task automatic beat(input bit last,input logic [7:0] value);
    while(!in_ready) @(negedge clk);
    in_valid=1; in_last=last; for(int c=0;c<64;c++) in_features[c]=value;
    @(negedge clk); in_valid=0; in_last=0;
  endtask
  initial begin
    in_valid=0;in_last=0;out_ready=0;for(int c=0;c<64;c++)in_features[c]=0;
    repeat(3)@(negedge clk);reset=0;
    beat(0,255); beat(0,255); beat(1,0);
    while(!out_valid)@(negedge clk);
    checks++;if(!out_error)errors++;
    for(int c=0;c<64;c++)begin checks++;if(out_features[c]!==0)errors++;end
    repeat(3)begin @(negedge clk);checks++;if(!out_valid||!out_error||in_ready)errors++;end
    out_ready=1;@(negedge clk);out_ready=0;checks++;if(out_valid||!in_ready)errors++;
    $display("POOL_SUM_OVERFLOW checks=%0d errors=%0d",checks,errors);
    if(errors)$fatal(1,"POOL_SUM_OVERFLOW FAIL");$finish;
  end
  initial begin #1000000;$fatal(1,"watchdog");end
endmodule
