`timescale 1ns/1ps
import graph_pkg::*;
module tb_pipeline_saturation #(parameter int LAYER=2, parameter int EVENTS=16,
    parameter string WEIGHTS_PATH="weights.mem");
 localparam int IN_CH=LAYER==2?8:LAYER==3?16:32, OUT_CH=IN_CH*2;
 localparam int ZI=LAYER==2?123:LAYER==3?147:135, ZW=LAYER==2?131:LAYER==3?114:119;
 localparam int ZO=LAYER==2?147:LAYER==3?135:118;
 localparam longint SCALE=LAYER==2?261778656:LAYER==3?302987200:263328320;
 localparam longint MULT=LAYER==2?62865412:LAYER==3?45890364:48936452;
 logic clk=0,reset=1; always #5 clk=~clk;
 event_type gi,pi,go,po; edge_type [MAX_EDGES-1:0] ged='0,ped='0,goe,poe;
 logic [7:0] gf[0:IN_CH-1],pf[0:IN_CH-1],gof[0:OUT_CH-1],pof[0:OUT_CH-1];
 logic gr,gb,pr,pb;
 logic [OUT_CH*8-1:0] g_data[0:EVENTS-1],p_data[0:EVENTS-1];
 integer g_accept_cycle[0:EVENTS-1],p_accept_cycle[0:EVENTS-1];
 integer cycle=0,gacc=0,pacc=0,gout=0,pout=0,compared=0,checks=0,errors=0;
 integer glatmin=999999,glatmax=0,glatsum=0,platmin=999999,platmax=0,platsum=0;
 integer gii_min=999999,gii_max=0,gii_sum=0,gii_count=0,pii_min=999999,pii_max=0,pii_sum=0,pii_count=0;
 integer goi_min=999999,goi_max=0,goi_sum=0,goi_count=0,poi_min=999999,poi_max=0,poi_sum=0,poi_count=0;
 integer last_gacc=-1,last_pacc=-1,last_gout=-1,last_pout=-1;
 integer issue_count=0,retire_count=0,last_issue=-1,issue_min=999999,issue_max=0,issue_sum=0,issue_count_i=0;
 integer issue_cycle_q[0:7],qwr=0,qrd=0,arith_min=999999,arith_max=0,arith_sum=0,arith_count=0,last_issue_channel=-1;
 integer watchdog=0; bit done=0;
 convolution_tiny_int8_bram_generalized #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) gold(.clk,.reset,.in_event(gi),.in_edges(ged),.in_features(gf),.ready(gr),.busy(gb),.out_event(go),.out_edges(goe),.out_features(gof));
 convolution_tiny_int8_bram_pipelined #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) pipe(.clk,.reset,.in_event(pi),.in_edges(ped),.in_features(pf),.ready(pr),.busy(pb),.out_event(po),.out_edges(poe),.out_features(pof));
 always @(negedge clk) begin if(gacc>=EVENTS) gi.valid=0; if(pacc>=EVENTS) pi.valid=0; end
 always @(posedge clk) begin
  cycle=cycle+1;
  if(!reset) begin
   checks=checks+1;
   if(gr===gb||pr===pb) begin errors=errors+1;$display("SAT_READY_BUSY cycle=%0d",cycle);end
   if(gi.valid&&gr) begin if(last_gacc>=0)begin integer d;d=cycle-last_gacc;if(d<gii_min)gii_min=d;if(d>gii_max)gii_max=d;gii_sum+=d;gii_count++;end last_gacc=cycle;g_accept_cycle[gacc]=cycle;gacc++;checks++;end
   if(pi.valid&&pr) begin if(last_pacc>=0)begin integer d;d=cycle-last_pacc;if(d<pii_min)pii_min=d;if(d>pii_max)pii_max=d;pii_sum+=d;pii_count++;end last_pacc=cycle;p_accept_cycle[pacc]=cycle;pacc++;checks++;end
   if(pipe.s1_valid) begin if(pipe.s1_channel!=0&&last_issue_channel>=0)begin integer d;d=cycle-last_issue;if(d<issue_min)issue_min=d;if(d>issue_max)issue_max=d;issue_sum+=d;issue_count_i++;end last_issue=cycle;last_issue_channel=pipe.s1_channel;issue_cycle_q[qwr]=cycle-1;qwr=(qwr+1)&7;issue_count++;end
   if(pipe.s3_valid) begin integer d;d=cycle-issue_cycle_q[qrd];qrd=(qrd+1)&7;if(d<arith_min)arith_min=d;if(d>arith_max)arith_max=d;arith_sum+=d;arith_count++;retire_count++;end
   if(go.valid) begin
    if(gout>=EVENTS)begin errors=errors+1;$display("SAT_GOLD_DUPLICATE");end
    else begin
     g_data[gout]='0;for(int c=0;c<OUT_CH;c++)g_data[gout][8*c+:8]=gof[c];
     if(cycle-g_accept_cycle[gout]<glatmin)glatmin=cycle-g_accept_cycle[gout];if(cycle-g_accept_cycle[gout]>glatmax)glatmax=cycle-g_accept_cycle[gout];glatsum+=cycle-g_accept_cycle[gout];
     if(last_gout>=0)begin integer d;d=cycle-last_gout;if(d<goi_min)goi_min=d;if(d>goi_max)goi_max=d;goi_sum+=d;goi_count++;end last_gout=cycle;gout++;checks+=2;
    end
   end
   if(po.valid) begin
    if(pout>=EVENTS)begin errors=errors+1;$display("SAT_PIPE_DUPLICATE");end
    else begin
     p_data[pout]='0;for(int c=0;c<OUT_CH;c++)p_data[pout][8*c+:8]=pof[c];
     if(cycle-p_accept_cycle[pout]<platmin)platmin=cycle-p_accept_cycle[pout];if(cycle-p_accept_cycle[pout]>platmax)platmax=cycle-p_accept_cycle[pout];platsum+=cycle-p_accept_cycle[pout];
     if(last_pout>=0)begin integer d;d=cycle-last_pout;if(d<poi_min)poi_min=d;if(d>poi_max)poi_max=d;poi_sum+=d;poi_count++;end last_pout=cycle;pout++;checks+=2;
    end
   end
   while(compared<gout&&compared<pout)begin
    checks+=OUT_CH;
    for(int c=0;c<OUT_CH;c++)if(g_data[compared][8*c+:8]!==p_data[compared][8*c+:8])begin errors=errors+1;$display("SAT_FEATURE index=%0d ch=%0d",compared,c);end
    compared++;
   end
  end
 end
 initial begin
  gi='0;pi='0;foreach(gf[i])begin gf[i]=i%2?255:0;pf[i]=i%2?255:0;end
  repeat(3)@(negedge clk);reset=0;@(negedge clk);
  gi='{t:10000,f:350,is_last:1,valid:1};pi=gi;
  while(gout<EVENTS||pout<EVENTS)begin @(negedge clk); watchdog++;if(watchdog>200000)$fatal(1,"saturation watchdog");end
  repeat(2)@(negedge clk);
  $display("PIPE_SAT layer=%0d events=%0d gold_accept=%0d pipe_accept=%0d gold_outputs=%0d pipe_outputs=%0d compared=%0d checks=%0d issue=%0d retire=%0d issue_ii=%0d/%0d/%0.2f arith_latency=%0d/%0d/%0.2f gold_accept_interval=%0d/%0d/%0.2f pipe_accept_interval=%0d/%0d/%0.2f gold_complete_interval=%0d/%0d/%0.2f pipe_complete_interval=%0d/%0d/%0.2f gold_latency=%0d/%0d/%0.2f pipe_latency=%0d/%0d/%0.2f cycles=%0d errors=%0d",LAYER,EVENTS,gacc,pacc,gout,pout,compared,checks,issue_count,retire_count,issue_min,issue_max,real'(issue_sum)/issue_count_i,arith_min,arith_max,real'(arith_sum)/arith_count,gii_min,gii_max,real'(gii_sum)/gii_count,pii_min,pii_max,real'(pii_sum)/pii_count,goi_min,goi_max,real'(goi_sum)/goi_count,poi_min,poi_max,real'(poi_sum)/poi_count,glatmin,glatmax,real'(glatsum)/EVENTS,platmin,platmax,real'(platsum)/EVENTS,cycle,errors);
  if(gacc!=EVENTS||pacc!=EVENTS||gout!=EVENTS||pout!=EVENTS||issue_count!=EVENTS*OUT_CH||retire_count!=issue_count||errors)$fatal(1,"saturation failed");done=1;$finish;
 end
 initial begin #100000000;if(!done)$fatal(1,"saturation watchdog");end
endmodule
