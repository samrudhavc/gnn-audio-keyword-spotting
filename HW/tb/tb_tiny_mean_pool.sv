`timescale 1ns/1ps
module tb_tiny_mean_pool;
    localparam int N=32780, SAMPLES=7;
    logic clk=0,reset=1; always #5 clk=~clk;
    logic in_valid,in_last,in_ready,out_valid,out_ready,out_error;
    logic [7:0] in_features[0:63],out_features[0:63];
    logic [512:0] events[0:N-1],expected[0:SAMPLES-1];
    integer checks=0,errors=0,sample=0;
    logic [511:0] held;
    logic held_error;
    tiny_mean_pool dut(.clk(clk),.reset(reset),.in_valid(in_valid),.in_last(in_last),.in_features(in_features),
        .in_ready(in_ready),.out_valid(out_valid),.out_ready(out_ready),.out_error(out_error),.out_features(out_features));
    initial begin
        $readmemh("../directed/events.mem",events);
        $readmemh("../directed/pooled.mem",expected);
        in_valid=0; in_last=0; out_ready=0; for(int c=0;c<64;c++) in_features[c]=0;
        repeat(3) @(negedge clk); reset=0;
        // No input boundary exists for an empty sample: no spontaneous output.
        repeat(80) begin @(negedge clk); checks++; if(out_valid) errors++; end
        for(int i=0;i<N;i++) begin
            while(!in_ready) @(negedge clk);
            in_valid=1; in_last=events[i][512];
            for(int c=0;c<64;c++) in_features[c]=events[i][c*8 +: 8];
            @(negedge clk); in_valid=0;
            if(events[i][512]) begin
                while(!out_valid) @(negedge clk);
                checks++; if(out_error !== expected[sample][512]) errors++;
                for(int c=0;c<64;c++) begin checks++; if(out_features[c] !== expected[sample][c*8 +: 8]) begin errors++; if(errors<10)$display("mismatch sample=%0d channel=%0d expected=%0d got=%0d",sample,c,expected[sample][c*8 +: 8],out_features[c]); end end
                for(int c=0;c<64;c++) held[c*8 +: 8]=out_features[c];
                held_error=out_error;
                repeat(4) begin
                    @(negedge clk); checks+=3;
                    if(!out_valid || in_ready || out_error !== held_error) errors++;
                    for(int c=0;c<64;c++) if(out_features[c] !== held[c*8 +: 8]) errors++;
                end
                out_ready=1; @(negedge clk); out_ready=0; sample++;
            end
        end
        // Abort once while accumulating and once during sequential division.
        for(int mode=0;mode<2;mode++) begin
            while(!in_ready) @(negedge clk);
            in_valid=1; in_last=(mode==1); @(negedge clk); in_valid=0;
            if(mode==1) repeat(5) @(negedge clk);
            reset=1; @(negedge clk); reset=0;
            repeat(70) begin @(negedge clk); checks++; if(out_valid) errors++; end
            checks++; if(!in_ready) errors++;
        end
        $display("POOL directed events=%0d samples=%0d checks=%0d errors=%0d",N,sample,checks,errors);
        if(errors || sample!=SAMPLES) $fatal(1,"POOL FAIL"); $finish;
    end
    initial begin #2000000; $fatal(1,"watchdog"); end
endmodule
