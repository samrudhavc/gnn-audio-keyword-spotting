`timescale 1ns/1ps
import graph_pkg::*;
module tb_pipeline_reset #(parameter int LAYER=2, parameter int CAPACITY=32, parameter string WEIGHTS_PATH="weights.mem");
 localparam int IN_CH=LAYER==2?8:LAYER==3?16:32, OUT_CH=IN_CH*2;
 localparam int ZI=LAYER==2?123:LAYER==3?147:135, ZW=LAYER==2?131:LAYER==3?114:119, ZO=LAYER==2?147:LAYER==3?135:118;
 localparam longint SCALE=LAYER==2?261778656:LAYER==3?302987200:263328320, MULT=LAYER==2?62865412:LAYER==3?45890364:48936452;
 logic clk=0, reset=1; always #5 clk=~clk;
 event_type gi,pi,go,po; edge_type [MAX_EDGES-1:0] ged, ped, goe, poe;
 logic [7:0] gf[0:IN_CH-1],pf[0:IN_CH-1],gof[0:OUT_CH-1],pof[0:OUT_CH-1];
 logic gr,gb,pr,pb; logic [31:0] em[0:CAPACITY-1]; logic [356:0] ed[0:CAPACITY-1];
 logic [IN_CH*8-1:0] fm[0:CAPACITY-1]; logic [OUT_CH*8-1:0] xm[0:CAPACITY-1];
 event_type gq[0:31],pq[0:31]; integer gqi[0:31],pqi[0:31];
 integer gacc=0,pacc=0,gout=0,pout=0,ghead=0,phead=0,gabort=0,pabort=0,checks=0,errors=0,cycle=0;
 integer gdrive=0,pdrive=0; string data; integer reset_cases=0, hold_accepts=0; bit done=0;
 convolution_tiny_int8_bram_generalized #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) gold(.clk,.reset,.in_event(gi),.in_edges(ged),.in_features(gf),.ready(gr),.busy(gb),.out_event(go),.out_edges(goe),.out_features(gof));
 convolution_tiny_int8_bram_pipelined #(.INPUT_FEATURES(IN_CH),.OUTPUT_FEATURES(OUT_CH),.INPUT_ZERO(ZI),.WEIGHT_ZERO(ZW),.OUTPUT_ZERO(ZO),.INPUT_SCALE_Q32(SCALE),.MULTIPLIER_Q32(MULT),.WEIGHTS_PATH(WEIGHTS_PATH)) pipe(.clk,.reset,.in_event(pi),.in_edges(ped),.in_features(pf),.ready(pr),.busy(pb),.out_event(po),.out_edges(poe),.out_features(pof));
 always @(posedge clk) begin
  cycle<=cycle+1;
  if(reset) begin gi.valid<=0; pi.valid<=0; end
  else begin
   checks=checks+1;
   if(gr===gb||pr===pb) begin errors=errors+1; $display("READY_BUSY_FAIL cycle=%0d",cycle); end
   if(gi.valid&&gr) begin gq[gacc]<=gi; gqi[gacc]<=gdrive; gacc<=gacc+1; end
   if(pi.valid&&pr) begin pq[pacc]<=pi; pqi[pacc]<=pdrive; pacc<=pacc+1; end
   if(go.valid) begin
    checks=checks+2; if(ghead>=gacc || go!==gq[ghead] || goe!==ed[gqi[ghead]] ) begin errors=errors+1; $display("GOLD_RETIRE_META out=%0d accepted=%0d",gout,gacc); end
    if(ghead<gacc) for(int c=0;c<OUT_CH;c++) begin checks=checks+1; if(gof[c]!==xm[gqi[ghead]][8*c+:8]) begin errors=errors+1; $display("GOLD_RETIRE_REF idx=%0d ch=%0d",gqi[ghead],c); end end
    gout<=gout+1; ghead<=ghead+1;
   end
   if(po.valid) begin
    checks=checks+2; if(phead>=pacc || po!==pq[phead] || poe!==ed[pqi[phead]]) begin errors=errors+1; $display("PIPE_RETIRE_META out=%0d accepted=%0d",pout,pacc); end
    if(phead<pacc) for(int c=0;c<OUT_CH;c++) begin checks=checks+1; if(pof[c]!==xm[pqi[phead]][8*c+:8]) begin errors=errors+1; $display("PIPE_RETIRE_REF idx=%0d ch=%0d",pqi[phead],c); end end
    pout<=pout+1; phead<=phead+1;
   end
  end
 end
 task automatic send_held(input integer ix);
  begin
   while(!gr||!pr) @(negedge clk);
   @(negedge clk); gi=event_type'(em[ix]); pi=event_type'(em[ix]); ged=ed[ix];ped=ed[ix];gdrive=ix;pdrive=ix;
   for(int j=0;j<IN_CH;j++) begin gf[j]=fm[ix][8*j+:8];pf[j]=fm[ix][8*j+:8];end
   fork
    begin do @(posedge clk); while(!gr); @(negedge clk);gi.valid=0;end
    begin do @(posedge clk); while(!pr); @(negedge clk);pi.valid=0;end
   join
  end
 endtask
 task automatic send_held_busy(input integer ix);
  begin
   @(negedge clk); gi=event_type'(em[ix]); pi=event_type'(em[ix]); ged=ed[ix];ped=ed[ix];gdrive=ix;pdrive=ix;
   for(int j=0;j<IN_CH;j++) begin gf[j]=fm[ix][8*j+:8];pf[j]=fm[ix][8*j+:8];end
   fork
    begin do @(posedge clk); while(!gr); @(negedge clk);gi.valid=0;end
    begin do @(posedge clk); while(!pr); @(negedge clk);pi.valid=0;end
   join
  end
 endtask
 task automatic pulse_reset;
  begin @(negedge clk);reset=1;gi.valid=0;pi.valid=0;@(posedge clk);@(negedge clk);reset=0; end
 endtask
 task automatic recover;
  integer gt,pt;
  begin gt=gout+1;pt=pout+1;send_held(0);wait(gout>=gt&&pout>=pt);repeat(2)@(negedge clk); end
 endtask
 task automatic active_reset(input integer phase,input string label);
  integer ga,pa,gbefore,pbefore,gcompleted,pcompleted,gaborted,paborted;
  begin
   ga=gacc;pa=pacc;gbefore=gout;pbefore=pout;send_held(0);
   case(phase)
    1: wait(pipe.state==2);
    2: wait(pipe.s1_valid);
    3: wait(pipe.s2_valid);
    4: wait(pipe.s3_valid);
    5: wait(pipe.state==3&&pipe.s3_valid);
    6: wait(pipe.state==3&&pipe.issue_done&&(pipe.s1_valid||pipe.s2_valid||pipe.s3_valid));
    7: wait(pipe.state==4);
    default: $fatal(1,"bad reset phase");
   endcase
   pulse_reset();repeat(3)@(negedge clk);
   gcompleted=gout-gbefore;pcompleted=pout-pbefore;
   if(gcompleted<0||gcompleted>1||pcompleted<0||pcompleted>1) begin errors++;$display("RESET_OUTCOUNT phase=%s",label);end
   gaborted=(gacc-ga)-gcompleted;paborted=(pacc-pa)-pcompleted;gabort+=gaborted;pabort+=paborted;ghead+=gaborted;phead+=paborted;reset_cases++;
   recover();
   $display("RESET_CASE layer=%0d phase=%s aborted_gold=%0d aborted_pipe=%0d",LAYER,label,gaborted,paborted);
  end
 endtask
 initial begin
  if(!$value$plusargs("DATA=%s",data))$fatal(1,"DATA required");
  $readmemh({data,"/events.mem"},em,0,22);$readmemh({data,"/edges.mem"},ed,0,22);$readmemh({data,"/features.mem"},fm,0,22);$readmemh({data,"/expected.mem"},xm,0,22);
  gi='0;pi='0;ged='0;ped='0;foreach(gf[j])begin gf[j]=0;pf[j]=0;end repeat(3)@(negedge clk);reset=0;
  // Idle reset and idle ready restoration.
  pulse_reset();#1;if(!gr||!pr)begin errors++;$display("IDLE_RESET_READY_FAIL");end
  active_reset(1,"position_prepare");active_reset(2,"partial_sum_valid");active_reset(3,"accumulator_valid");active_reset(4,"requantized_valid");active_reset(5,"max_retirement");active_reset(6,"pipeline_drain");active_reset(7,"before_context_writeback");
  // Hold the next valid transaction while each engine is busy. Each valid is
  // independently removed on that engine's ready/valid acceptance edge.
  send_held(0);send_held_busy(1);hold_accepts+=2;wait(gout+gabort>=gacc&&pout+pabort>=pacc);
  repeat(4)@(negedge clk);
  $display("PIPE_RESET layer=%0d accepted_gold=%0d completed_gold=%0d aborted_gold=%0d accepted_pipe=%0d completed_pipe=%0d aborted_pipe=%0d reset_cases=%0d held_transactions=%0d checks=%0d errors=%0d",LAYER,gacc,gout,gabort,pacc,pout,pabort,reset_cases,hold_accepts,checks,errors);
  if(gacc!=gout+gabort||pacc!=pout+pabort||reset_cases!=7||hold_accepts!=2||errors)$fatal(1,"reset/handshake failed");done=1;$finish;
 end
 initial begin #30000000;if(!done)$fatal(1,"reset test watchdog");end
endmodule
