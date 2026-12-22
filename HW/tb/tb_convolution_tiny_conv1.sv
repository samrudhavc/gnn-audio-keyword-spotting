`timescale 1ns / 1ps
import graph_pkg::*;
module tb_convolution_tiny_conv1;
    parameter integer CAPACITY = 12000;
    logic clk=0, reset=1;
    always #5 clk=~clk;
    event_type in_event, out_event;
    edge_type [MAX_EDGES-1:0] in_edges, out_edges;
    logic [15:0] tf, ff;
    logic ready, busy;
    logic [7:0] output_features [0:7];
    logic [31:0] ev [0:CAPACITY-1];
    logic [356:0] edges [0:CAPACITY-1];
    logic [31:0] feats [0:CAPACITY-1];
    logic [63:0] expected [0:CAPACITY-1];
    string dir, filename;
    integer n, errors=0, checks=0;
    convolution_tiny_conv1 #(.WEIGHTS_PATH("../../../mem_tiny/conv_1_weights.mem")) dut (
        .clk(clk), .reset(reset), .in_event(in_event), .in_edges(in_edges),
        .t_feature(tf), .f_feature(ff), .ready(ready), .busy(busy),
        .out_event(out_event), .out_edges(out_edges), .out_features(output_features)
    );
    initial begin
        if (!$value$plusargs("DIR=%s",dir) || !$value$plusargs("N=%d",n)) $fatal(1,"DIR and N required");
        filename={dir,"/events.mem"}; $readmemh(filename,ev,0,n-1);
        filename={dir,"/edges.mem"}; $readmemh(filename,edges,0,n-1);
        filename={dir,"/features.mem"}; $readmemh(filename,feats,0,n-1);
        filename={dir,"/integer.mem"}; $readmemh(filename,expected,0,n-1);
        in_event='0; in_edges='0; tf=0; ff=0;
        repeat (3) @(negedge clk); reset=0;
        for (int i=0; i<n; i++) begin
            while (!ready) @(negedge clk);
            in_event=ev[i]; in_edges=edges[i]; tf=feats[i][31:16]; ff=feats[i][15:0];
            @(negedge clk); in_event='0;
            while (!out_event.valid) @(negedge clk);
            checks++;
            if (out_event !== event_type'(ev[i]) || out_edges !== edges[i]) begin
                errors++; if (errors < 10) $display("metadata mismatch event=%0d",i);
            end
            for (int c=0; c<8; c++) begin
                checks++;
                if (output_features[c] !== expected[i][8*c +: 8]) begin
                    errors++; if (errors < 10) $display("mismatch event=%0d channel=%0d expected=%0d got=%0d", i,c,expected[i][8*c +: 8],output_features[c]);
                end
            end
        end
        $display("CONV1 RESULTS events=%0d checks=%0d errors=%0d",n,checks,errors);
        if (errors) $fatal(1,"CONV1 FAILED");
        $finish;
    end
    initial begin #20000000; $fatal(1,"timeout"); end
endmodule
