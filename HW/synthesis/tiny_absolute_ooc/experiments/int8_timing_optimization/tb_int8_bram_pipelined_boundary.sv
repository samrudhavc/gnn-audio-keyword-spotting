`timescale 1ns/1ps
import graph_pkg::*;
module tb_pipeline_boundary #(
 parameter int LAYER=2, parameter int CAPACITY=32, parameter string WEIGHTS_PATH="weights.mem"
);
 localparam int IN_CH=LAYER==2?8:LAYER==3?16:32;
 localparam int OUT_CH=IN_CH*2;
 localparam int ZI=LAYER==2?123:LAYER==3?147:135;
 localparam int ZW=LAYER==2?131:LAYER==3?114:119;
 localparam int ZO=LAYER==2?147:LAYER==3?135:118;
 localparam longint SCALE=LAYER==2?261778656:LAYER==3?302987200:263328320;
 localparam longint MULT=LAYER==2?62865412:LAYER==3?45890364:48936452;
 logic clk=0, reset=1; always #5 clk=~clk;
 event_type iev, ge, pe; edge_type [MAX_EDGES-1:0] ie, ged, ped;
 logic [7:0] features[0:IN_CH-1], gf[0:OUT_CH-1], pf[0:OUT_CH-1];
 logic gr,gb,pr,pb;
 logic [31:0] evmem[0:CAPACITY-1]; logic [356:0] edmem[0:CAPACITY-1];
 logic [IN_CH*8-1:0] fmem[0:CAPACITY-1]; logic [OUT_CH*8-1:0] exmem[0:CAPACITY-1]; logic [183:0] arithmem[0:3];
 string data; integer n,errors=0,checks=0,accepted=0,gout=0,pout=0,cycles=0;
 integer gsum=0,psum=0,gmin=999999,gmax=0,pmin=999999,pmax=0;
 integer issue_count=0,retire_count=0,issue_next=0,retire_next=0,arithmetic_checks=0;
 bit done=0;
 convolution_tiny_int8_bram_generalized #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) gold
 (.clk,.reset,.in_event(iev),.in_edges(ie),.in_features(features),.ready(gr),.busy(gb),.out_event(ge),.out_edges(ged),.out_features(gf));
 convolution_tiny_int8_bram_pipelined #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) pipe
 (.clk,.reset,.in_event(iev),.in_edges(ie),.in_features(features),.ready(pr),.busy(pb),.out_event(pe),.out_edges(ped),.out_features(pf));
 always @(posedge clk) begin
   cycles<=cycles+1;
   if (!reset) begin
     checks=checks+1;
     if (gr===gb || pr===pb) begin errors=errors+1; $display("BOUNDARY READY_BUSY cycle=%0d",cycles); end
     if (pipe.s1_valid) begin
       issue_count<=issue_count+1;
       if (pipe.s1_channel != issue_next) begin errors=errors+1; $display("ISSUE_ORDER expected=%0d got=%0d slot=%0d",issue_next,pipe.s1_channel,pipe.s1_slot); end
       issue_next <= pipe.s1_channel==OUT_CH-1 ? 0 : issue_next+1;
     end
     if (pipe.s2_valid && pipe.s2_channel>=2 && pipe.s2_channel<=5) begin
       checks=checks+3; arithmetic_checks=arithmetic_checks+1;
       if (pipe.accumulator_reg !== arithmem[pipe.s2_channel-2][39:0] || pipe.product_next !== arithmem[pipe.s2_channel-2][111:40] || pipe.quotient_next !== arithmem[pipe.s2_channel-2][183:112]) begin errors=errors+1; $display("ARITH_BOUNDARY_FAIL layer=%0d ch=%0d acc=%h product=%h quotient=%h",LAYER,pipe.s2_channel,pipe.accumulator_reg,pipe.product_next,pipe.quotient_next); end
     end
     if (pipe.s3_valid) begin
       retire_count<=retire_count+1;
       if (pipe.s3_channel != retire_next) begin errors=errors+1; $display("RETIRE_ORDER expected=%0d got=%0d slot=%0d",retire_next,pipe.s3_channel,pipe.s3_slot); end
       retire_next <= pipe.s3_channel==OUT_CH-1 ? 0 : retire_next+1;
     end
     if (pipe.state==4 && (issue_count!=retire_count)) begin errors=errors+1; $display("EARLY_FINISH issue=%0d retire=%0d",issue_count,retire_count); end
   end
 end
 task automatic send_one(input integer ix);
   integer startc,gc,pc; event_type evg,evp; edge_type [MAX_EDGES-1:0] eg,ep;
   logic [7:0] a[0:OUT_CH-1],b[0:OUT_CH-1];
   begin
     while (!gr || !pr) @(negedge clk);
     @(negedge clk); iev=event_type'(evmem[ix]); ie=edmem[ix];
     for(int j=0;j<IN_CH;j++) features[j]=fmem[ix][8*j+:8];
     startc=cycles;
     @(negedge clk); iev='0; ie='0; accepted++;
     fork
       begin wait(ge.valid); #1; evg=ge; eg=ged; gc=cycles; for(int j=0;j<OUT_CH;j++) a[j]=gf[j]; end
       begin wait(pe.valid); #1; evp=pe; ep=ped; pc=cycles; for(int j=0;j<OUT_CH;j++) b[j]=pf[j]; end
     join
     checks+=2;
     if(evg!==evp || eg!==ep || evg!==event_type'(evmem[ix]) || eg!==edmem[ix]) begin errors++; $display("META_FAIL event=%0d",ix); end
     for(int j=0;j<OUT_CH;j++) begin checks+=2; if(a[j]!==b[j]) begin errors++; $display("ENGINE_FAIL event=%0d ch=%0d gold=%0d pipe=%0d",ix,j,a[j],b[j]); end if(b[j]!==exmem[ix][8*j+:8]) begin errors++; $display("REF_FAIL event=%0d ch=%0d expected=%0d got=%0d",ix,j,exmem[ix][8*j+:8],b[j]); end end
     gout++; pout++; if(gc-startc<gmin)gmin=gc-startc; if(gc-startc>gmax)gmax=gc-startc; if(pc-startc<pmin)pmin=pc-startc; if(pc-startc>pmax)pmax=pc-startc; gsum+=gc-startc; psum+=pc-startc;
   end
 endtask
 initial begin
   if(!$value$plusargs("DATA=%s",data)||!$value$plusargs("N=%d",n)) $fatal(1,"DATA and N required");
   $readmemh({data,"/events.mem"},evmem,0,n-1); $readmemh({data,"/edges.mem"},edmem,0,n-1); $readmemh({data,"/features.mem"},fmem,0,n-1); $readmemh({data,"/expected.mem"},exmem,0,n-1); $readmemh({data,"/arithmetic.mem"},arithmem,0,3);
   iev='0;ie='0;foreach(features[j])features[j]=0; repeat(3)@(negedge clk);reset=0;
   for(int i=0;i<n;i++)send_one(i); repeat(3)@(negedge clk);
   $display("PIPE_BOUNDARY layer=%0d events=%0d accepted=%0d outputs=%0d checks=%0d errors=%0d issue_tokens=%0d retire_tokens=%0d arithmetic_checks=%0d gold_latency=%0d/%0d/%0.2f pipe_latency=%0d/%0d/%0.2f cycles=%0d",LAYER,n,accepted,pout,checks,errors,issue_count,retire_count,arithmetic_checks,gmin,gmax,real'(gsum)/n,pmin,pmax,real'(psum)/n,cycles);
   if(accepted!=n||gout!=n||pout!=n||issue_count!=44*OUT_CH||retire_count!=issue_count||arithmetic_checks!=176||errors) $fatal(1,"boundary verification failed");
   done=1;$finish;
 end
 initial begin #100000000; if(!done)$fatal(1,"boundary watchdog"); end
endmodule
