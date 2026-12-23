`timescale 1ns/1ps
import graph_pkg::*;
module tb_tiny_int8_arithmetic;
    logic clk=0,reset=1; always #5 clk=~clk;
    event_type in_event,out_event;
    edge_type [MAX_EDGES-1:0] in_edges,out_edges;
    logic [7:0] in_features[0:7],out_features[0:15];
    logic ready,busy;
    integer checks=0;
    convolution_tiny_int8 #(.WEIGHTS_PATH("../../../mem_tiny/conv_2_weights.mem")) dut(
      .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(in_features),
      .ready(ready),.busy(busy),.out_event(out_event),.out_edges(out_edges),.out_features(out_features));
    // All raw weights are the weight zero point, so the message accumulator is
    // exactly the signed bias. Expected Q32 results are independently computed.
    task automatic trial(input logic signed [31:0] bias, input logic signed [71:0] rounded, input logic [7:0] saturated);
      while(!ready) @(negedge clk);
      dut.weight_words[0]=64'h8383838383838383;
      dut.weight_words[1]={8'h83,8'h83,16'b0,bias};
      in_event='0; in_event.valid=1; in_event.is_last=1; in_event.f=100;
      @(negedge clk); in_event='0;
      while(!(dut.slot==21 && dut.channel_index==0 && dut.state==2)) @(negedge clk);
      checks+=2;
      if($signed(dut.quotient) !== rounded || dut.message_result !== saturated)
        $fatal(1,"bias=%0d rounded=%0d expected=%0d saturated=%0d expected=%0d",bias,$signed(dut.quotient),rounded,dut.message_result,saturated);
      while(!out_event.valid) @(negedge clk);
      checks++;
      if(out_features[0] !== (saturated>147 ? saturated : 8'd147)) $fatal(1,"ReLU/max mismatch");
      @(negedge clk);
    endtask
    initial begin
      in_event='0; in_edges='0; for(int c=0;c<8;c++) in_features[c]=0;
      repeat(3) @(negedge clk); reset=0;
      trial(0,0,147); trial(100,1,148); trial(-100,-1,146);
      trial(10000,146,255); trial(-20000,-293,0);
      trial(536870912,7858176,255); trial(-536870912,-7858176,0);
      $display("INT8_ARITHMETIC checks=%0d errors=0",checks); $finish;
    end
    initial begin #100000; $fatal(1,"watchdog"); end
endmodule
