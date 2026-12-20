`timescale 1ns / 1ps

module tb_tiny_conv1_mac;

logic clk = 0;
logic reset = 1;
logic in_valid = 0;
logic out_valid;
logic signed [16:0] features [3:0];
logic signed [16:0] weights [3:0];
logic signed [31:0] bias;
logic [7:0] result;
integer errors = 0;

always #5 clk = ~clk;

vector_multiplication_tiny #(
    .INPUT_DIM(4),
    .PRECISION_IN(16),
    .PRECISION_WEIGHT(16),
    .PRECISION_OUT(8),
    .MULTIPLIER(229),
    .ZERO_POINT(123)
) dut (
    .clk(clk),
    .reset(reset),
    .in_valid(in_valid),
    .feature_matrix(features),
    .weight_matrix(weights),
    .bias(bias),
    .output_matrix(result),
    .out_valid(out_valid)
);

initial begin
    repeat (3) @(negedge clk);
    reset = 0;

    // Test 1, channel 0
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd15364;
    weights[1] = 17'sd4539;
    weights[2] = -17'sd8830;
    weights[3] = 17'sd9661;
    bias = -32'sd579765952;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd92) begin
        $display("FAIL test=1 channel=0 expected=92 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=0 result=%0d", result);
    end

    // Test 1, channel 1
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd9856;
    weights[1] = 17'sd37274;
    weights[2] = 17'sd5511;
    weights[3] = -17'sd5768;
    bias = -32'sd1869522432;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd23) begin
        $display("FAIL test=1 channel=1 expected=23 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=1 result=%0d", result);
    end

    // Test 1, channel 2
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd1776;
    weights[1] = 17'sd108;
    weights[2] = 17'sd2001;
    weights[3] = 17'sd16106;
    bias = -32'sd508500160;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd96) begin
        $display("FAIL test=1 channel=2 expected=96 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=2 result=%0d", result);
    end

    // Test 1, channel 3
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd25328;
    weights[1] = -17'sd12045;
    weights[2] = 17'sd9491;
    weights[3] = 17'sd8512;
    bias = -32'sd146163680;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd115) begin
        $display("FAIL test=1 channel=3 expected=115 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=3 result=%0d", result);
    end

    // Test 1, channel 4
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd2344;
    weights[1] = -17'sd13277;
    weights[2] = -17'sd18549;
    weights[3] = -17'sd9966;
    bias = 32'sd1295502976;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd192) begin
        $display("FAIL test=1 channel=4 expected=192 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=4 result=%0d", result);
    end

    // Test 1, channel 5
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = -17'sd10373;
    weights[1] = 17'sd26518;
    weights[2] = 17'sd2015;
    weights[3] = 17'sd10895;
    bias = -32'sd1478015232;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd44) begin
        $display("FAIL test=1 channel=5 expected=44 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=5 result=%0d", result);
    end

    // Test 1, channel 6
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd2520;
    weights[1] = 17'sd5470;
    weights[2] = 17'sd12604;
    weights[3] = -17'sd5684;
    bias = -32'sd337448480;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd105) begin
        $display("FAIL test=1 channel=6 expected=105 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=6 result=%0d", result);
    end

    // Test 1, channel 7
    @(negedge clk);
    features[0] = 17'sd0;
    features[1] = 17'sd0;
    features[2] = 17'sd0;
    features[3] = 17'sd0;
    weights[0] = 17'sd8058;
    weights[1] = -17'sd25138;
    weights[2] = 17'sd248;
    weights[3] = -17'sd10898;
    bias = 32'sd1402276608;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd198) begin
        $display("FAIL test=1 channel=7 expected=198 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=1 channel=7 result=%0d", result);
    end

    // Test 2, channel 0
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd15364;
    weights[1] = 17'sd4539;
    weights[2] = -17'sd8830;
    weights[3] = 17'sd9661;
    bias = -32'sd579765952;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd165) begin
        $display("FAIL test=2 channel=0 expected=165 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=0 result=%0d", result);
    end

    // Test 2, channel 1
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd9856;
    weights[1] = 17'sd37274;
    weights[2] = 17'sd5511;
    weights[3] = -17'sd5768;
    bias = -32'sd1869522432;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd187) begin
        $display("FAIL test=2 channel=1 expected=187 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=1 result=%0d", result);
    end

    // Test 2, channel 2
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd1776;
    weights[1] = 17'sd108;
    weights[2] = 17'sd2001;
    weights[3] = 17'sd16106;
    bias = -32'sd508500160;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd166) begin
        $display("FAIL test=2 channel=2 expected=166 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=2 result=%0d", result);
    end

    // Test 2, channel 3
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd25328;
    weights[1] = -17'sd12045;
    weights[2] = 17'sd9491;
    weights[3] = 17'sd8512;
    bias = -32'sd146163680;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd225) begin
        $display("FAIL test=2 channel=3 expected=225 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=3 result=%0d", result);
    end

    // Test 2, channel 4
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd2344;
    weights[1] = -17'sd13277;
    weights[2] = -17'sd18549;
    weights[3] = -17'sd9966;
    bias = 32'sd1295502976;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd54) begin
        $display("FAIL test=2 channel=4 expected=54 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=4 result=%0d", result);
    end

    // Test 2, channel 5
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = -17'sd10373;
    weights[1] = 17'sd26518;
    weights[2] = 17'sd2015;
    weights[3] = 17'sd10895;
    bias = -32'sd1478015232;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd146) begin
        $display("FAIL test=2 channel=5 expected=146 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=5 result=%0d", result);
    end

    // Test 2, channel 6
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd2520;
    weights[1] = 17'sd5470;
    weights[2] = 17'sd12604;
    weights[3] = -17'sd5684;
    bias = -32'sd337448480;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd157) begin
        $display("FAIL test=2 channel=6 expected=157 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=6 result=%0d", result);
    end

    // Test 2, channel 7
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd65535;
    features[2] = 17'sd65535;
    features[3] = 17'sd65535;
    weights[0] = 17'sd8058;
    weights[1] = -17'sd25138;
    weights[2] = 17'sd248;
    weights[3] = -17'sd10898;
    bias = 32'sd1402276608;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd101) begin
        $display("FAIL test=2 channel=7 expected=101 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=2 channel=7 result=%0d", result);
    end

    // Test 3, channel 0
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd15364;
    weights[1] = 17'sd4539;
    weights[2] = -17'sd8830;
    weights[3] = 17'sd9661;
    bias = -32'sd579765952;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd94) begin
        $display("FAIL test=3 channel=0 expected=94 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=0 result=%0d", result);
    end

    // Test 3, channel 1
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd9856;
    weights[1] = 17'sd37274;
    weights[2] = 17'sd5511;
    weights[3] = -17'sd5768;
    bias = -32'sd1869522432;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd27) begin
        $display("FAIL test=3 channel=1 expected=27 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=1 result=%0d", result);
    end

    // Test 3, channel 2
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd1776;
    weights[1] = 17'sd108;
    weights[2] = 17'sd2001;
    weights[3] = 17'sd16106;
    bias = -32'sd508500160;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd100) begin
        $display("FAIL test=3 channel=2 expected=100 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=2 result=%0d", result);
    end

    // Test 3, channel 3
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd25328;
    weights[1] = -17'sd12045;
    weights[2] = 17'sd9491;
    weights[3] = 17'sd8512;
    bias = -32'sd146163680;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd119) begin
        $display("FAIL test=3 channel=3 expected=119 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=3 result=%0d", result);
    end

    // Test 3, channel 4
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd2344;
    weights[1] = -17'sd13277;
    weights[2] = -17'sd18549;
    weights[3] = -17'sd9966;
    bias = 32'sd1295502976;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd186) begin
        $display("FAIL test=3 channel=4 expected=186 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=4 result=%0d", result);
    end

    // Test 3, channel 5
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = -17'sd10373;
    weights[1] = 17'sd26518;
    weights[2] = 17'sd2015;
    weights[3] = 17'sd10895;
    bias = -32'sd1478015232;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd49) begin
        $display("FAIL test=3 channel=5 expected=49 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=5 result=%0d", result);
    end

    // Test 3, channel 6
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd2520;
    weights[1] = 17'sd5470;
    weights[2] = 17'sd12604;
    weights[3] = -17'sd5684;
    bias = -32'sd337448480;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd107) begin
        $display("FAIL test=3 channel=6 expected=107 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=6 result=%0d", result);
    end

    // Test 3, channel 7
    @(negedge clk);
    features[0] = 17'sd1000;
    features[1] = 17'sd2000;
    features[2] = 17'sd3000;
    features[3] = 17'sd4000;
    weights[0] = 17'sd8058;
    weights[1] = -17'sd25138;
    weights[2] = 17'sd248;
    weights[3] = -17'sd10898;
    bias = 32'sd1402276608;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd193) begin
        $display("FAIL test=3 channel=7 expected=193 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=3 channel=7 result=%0d", result);
    end

    // Test 4, channel 0
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd15364;
    weights[1] = 17'sd4539;
    weights[2] = -17'sd8830;
    weights[3] = 17'sd9661;
    bias = -32'sd579765952;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd128) begin
        $display("FAIL test=4 channel=0 expected=128 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=0 result=%0d", result);
    end

    // Test 4, channel 1
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd9856;
    weights[1] = 17'sd37274;
    weights[2] = 17'sd5511;
    weights[3] = -17'sd5768;
    bias = -32'sd1869522432;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd105) begin
        $display("FAIL test=4 channel=1 expected=105 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=1 result=%0d", result);
    end

    // Test 4, channel 2
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd1776;
    weights[1] = 17'sd108;
    weights[2] = 17'sd2001;
    weights[3] = 17'sd16106;
    bias = -32'sd508500160;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd131) begin
        $display("FAIL test=4 channel=2 expected=131 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=2 result=%0d", result);
    end

    // Test 4, channel 3
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd25328;
    weights[1] = -17'sd12045;
    weights[2] = 17'sd9491;
    weights[3] = 17'sd8512;
    bias = -32'sd146163680;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd170) begin
        $display("FAIL test=4 channel=3 expected=170 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=3 result=%0d", result);
    end

    // Test 4, channel 4
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd2344;
    weights[1] = -17'sd13277;
    weights[2] = -17'sd18549;
    weights[3] = -17'sd9966;
    bias = 32'sd1295502976;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd123) begin
        $display("FAIL test=4 channel=4 expected=123 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=4 result=%0d", result);
    end

    // Test 4, channel 5
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = -17'sd10373;
    weights[1] = 17'sd26518;
    weights[2] = 17'sd2015;
    weights[3] = 17'sd10895;
    bias = -32'sd1478015232;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd95) begin
        $display("FAIL test=4 channel=5 expected=95 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=5 result=%0d", result);
    end

    // Test 4, channel 6
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd2520;
    weights[1] = 17'sd5470;
    weights[2] = 17'sd12604;
    weights[3] = -17'sd5684;
    bias = -32'sd337448480;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd131) begin
        $display("FAIL test=4 channel=6 expected=131 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=6 result=%0d", result);
    end

    // Test 4, channel 7
    @(negedge clk);
    features[0] = 17'sd32768;
    features[1] = 17'sd32768;
    features[2] = 17'sd32768;
    features[3] = 17'sd32768;
    weights[0] = 17'sd8058;
    weights[1] = -17'sd25138;
    weights[2] = 17'sd248;
    weights[3] = -17'sd10898;
    bias = 32'sd1402276608;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd149) begin
        $display("FAIL test=4 channel=7 expected=149 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=4 channel=7 result=%0d", result);
    end

    // Test 5, channel 0
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd15364;
    weights[1] = 17'sd4539;
    weights[2] = -17'sd8830;
    weights[3] = 17'sd9661;
    bias = -32'sd579765952;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd116) begin
        $display("FAIL test=5 channel=0 expected=116 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=0 result=%0d", result);
    end

    // Test 5, channel 1
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd9856;
    weights[1] = 17'sd37274;
    weights[2] = 17'sd5511;
    weights[3] = -17'sd5768;
    bias = -32'sd1869522432;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd69) begin
        $display("FAIL test=5 channel=1 expected=69 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=1 result=%0d", result);
    end

    // Test 5, channel 2
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd1776;
    weights[1] = 17'sd108;
    weights[2] = 17'sd2001;
    weights[3] = 17'sd16106;
    bias = -32'sd508500160;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd124) begin
        $display("FAIL test=5 channel=2 expected=124 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=2 result=%0d", result);
    end

    // Test 5, channel 3
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd25328;
    weights[1] = -17'sd12045;
    weights[2] = 17'sd9491;
    weights[3] = 17'sd8512;
    bias = -32'sd146163680;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd112) begin
        $display("FAIL test=5 channel=3 expected=112 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=3 result=%0d", result);
    end

    // Test 5, channel 4
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd2344;
    weights[1] = -17'sd13277;
    weights[2] = -17'sd18549;
    weights[3] = -17'sd9966;
    bias = 32'sd1295502976;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd155) begin
        $display("FAIL test=5 channel=4 expected=155 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=4 result=%0d", result);
    end

    // Test 5, channel 5
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = -17'sd10373;
    weights[1] = 17'sd26518;
    weights[2] = 17'sd2015;
    weights[3] = 17'sd10895;
    bias = -32'sd1478015232;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd103) begin
        $display("FAIL test=5 channel=5 expected=103 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=5 result=%0d", result);
    end

    // Test 5, channel 6
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd2520;
    weights[1] = 17'sd5470;
    weights[2] = 17'sd12604;
    weights[3] = -17'sd5684;
    bias = -32'sd337448480;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd103) begin
        $display("FAIL test=5 channel=6 expected=103 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=6 result=%0d", result);
    end

    // Test 5, channel 7
    @(negedge clk);
    features[0] = 17'sd66;
    features[1] = 17'sd28086;
    features[2] = 17'sd0;
    features[3] = 17'sd32768;
    weights[0] = 17'sd8058;
    weights[1] = -17'sd25138;
    weights[2] = 17'sd248;
    weights[3] = -17'sd10898;
    bias = 32'sd1402276608;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd141) begin
        $display("FAIL test=5 channel=7 expected=141 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=5 channel=7 result=%0d", result);
    end

    // Test 6, channel 0
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd15364;
    weights[1] = 17'sd4539;
    weights[2] = -17'sd8830;
    weights[3] = 17'sd9661;
    bias = -32'sd579765952;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd115) begin
        $display("FAIL test=6 channel=0 expected=115 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=0 result=%0d", result);
    end

    // Test 6, channel 1
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd9856;
    weights[1] = 17'sd37274;
    weights[2] = 17'sd5511;
    weights[3] = -17'sd5768;
    bias = -32'sd1869522432;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd77) begin
        $display("FAIL test=6 channel=1 expected=77 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=1 result=%0d", result);
    end

    // Test 6, channel 2
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd1776;
    weights[1] = 17'sd108;
    weights[2] = 17'sd2001;
    weights[3] = 17'sd16106;
    bias = -32'sd508500160;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd109) begin
        $display("FAIL test=6 channel=2 expected=109 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=2 result=%0d", result);
    end

    // Test 6, channel 3
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd25328;
    weights[1] = -17'sd12045;
    weights[2] = 17'sd9491;
    weights[3] = 17'sd8512;
    bias = -32'sd146163680;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd237) begin
        $display("FAIL test=6 channel=3 expected=237 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=3 result=%0d", result);
    end

    // Test 6, channel 4
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd2344;
    weights[1] = -17'sd13277;
    weights[2] = -17'sd18549;
    weights[3] = -17'sd9966;
    bias = 32'sd1295502976;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd135) begin
        $display("FAIL test=6 channel=4 expected=135 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=4 result=%0d", result);
    end

    // Test 6, channel 5
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = -17'sd10373;
    weights[1] = 17'sd26518;
    weights[2] = 17'sd2015;
    weights[3] = 17'sd10895;
    bias = -32'sd1478015232;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd15) begin
        $display("FAIL test=6 channel=5 expected=15 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=5 result=%0d", result);
    end

    // Test 6, channel 6
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd2520;
    weights[1] = 17'sd5470;
    weights[2] = 17'sd12604;
    weights[3] = -17'sd5684;
    bias = -32'sd337448480;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd158) begin
        $display("FAIL test=6 channel=6 expected=158 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=6 result=%0d", result);
    end

    // Test 6, channel 7
    @(negedge clk);
    features[0] = 17'sd65535;
    features[1] = 17'sd0;
    features[2] = 17'sd65535;
    features[3] = 17'sd0;
    weights[0] = 17'sd8058;
    weights[1] = -17'sd25138;
    weights[2] = 17'sd248;
    weights[3] = -17'sd10898;
    bias = 32'sd1402276608;
    in_valid = 1;
    @(posedge clk);
    #1;
    if (!out_valid || result !== 8'd227) begin
        $display("FAIL test=6 channel=7 expected=227 got=%0d", result);
        errors = errors + 1;
    end else begin
        $display("PASS test=6 channel=7 result=%0d", result);
    end

    @(negedge clk);
    in_valid = 0;

    if (errors == 0)
        $display("ALL 48 TESTS PASSED");
    else
        $fatal(1, "FAILED: %0d errors", errors);

//    $finish;
end
endmodule
