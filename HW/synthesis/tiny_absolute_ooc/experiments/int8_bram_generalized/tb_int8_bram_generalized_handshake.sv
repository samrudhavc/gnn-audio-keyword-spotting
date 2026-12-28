`timescale 1ns/1ps
import graph_pkg::*;
module tb_int8_bram_generalized_handshake #(
    parameter string WEIGHTS_PATH="/home/sam/MAINPROJECT/RepoGNN/gcnn-audio-fpga-main/HW/mem_tiny/conv_2_weights.mem"
);
    logic clk=0,reset=1;
    always #5 clk=~clk;
    event_type in_event,og,ob;
    edge_type [MAX_EDGES-1:0] in_edges,eg,eb;
    logic [7:0] inf[0:7],fg[0:15],fb[0:15];
    logic rg,bg,rb,bb;
    event_type accepted_event[0:31];
    edge_type [MAX_EDGES-1:0] accepted_edges[0:31];
    integer accepted_cycle[0:31];
    integer cycle=0,accepted=0,outputs_g=0,outputs_b=0,aborted=0,next_expected=0;
    integer errors=0,checks=0,interval_sum=0,last_accept=-1;
    integer latency_g_min=999999,latency_g_max=0,latency_g_sum=0;
    integer latency_b_min=999999,latency_b_max=0,latency_b_sum=0;
    bit done=0;

    convolution_tiny_int8 #(.INPUT_FEATURES(8),.OUTPUT_FEATURES(16),.INPUT_ZERO(123),.WEIGHT_ZERO(131),.OUTPUT_ZERO(147),.INPUT_SCALE_Q32(261778656),.MULTIPLIER_Q32(62865412),.WEIGHTS_PATH(WEIGHTS_PATH)) gold(
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(inf),.ready(rg),.busy(bg),.out_event(og),.out_edges(eg),.out_features(fg));
    convolution_tiny_int8_bram_generalized #(.INPUT_FEATURES(8),.OUTPUT_FEATURES(16),.INPUT_ZERO(123),.WEIGHT_ZERO(131),.OUTPUT_ZERO(147),.INPUT_SCALE_Q32(261778656),.MULTIPLIER_Q32(62865412),.WEIGHTS_PATH(WEIGHTS_PATH)) bram(
        .clk(clk),.reset(reset),.in_event(in_event),.in_edges(in_edges),.in_features(inf),.ready(rb),.busy(bb),.out_event(ob),.out_edges(eb),.out_features(fb));

    always @(posedge clk) begin
        cycle = cycle+1;
        if(reset) begin
            if(accepted > next_expected) begin
                aborted = aborted+1;
                next_expected = next_expected+1;
                checks = checks+1;
            end
        end else begin
            checks = checks+1;
            if(rg!==rb || bg!==bb || rg===bg) begin errors=errors+1; $display("HB_READY_BUSY cycle=%0d",cycle); end
            if(in_event.valid && rg && rb) begin
                accepted_event[accepted]=in_event;
                accepted_edges[accepted]=in_edges;
                accepted_cycle[accepted]=cycle;
                if(last_accept>=0) interval_sum=interval_sum+cycle-last_accept;
                last_accept=cycle;
                accepted=accepted+1;
            end
            #1;
            if(og.valid!==ob.valid) begin errors=errors+1; $display("HB_VALID_SKEW cycle=%0d",cycle); end
            if(og.valid) begin
                checks=checks+1;
                if(next_expected>=accepted) begin errors=errors+1; $display("HB_UNEXPECTED_OUTPUT"); end
                else begin
                    if(og!==ob || eg!==eb) begin errors=errors+1; $display("HB_PAIR_METADATA index=%0d",next_expected); end
                    if(og!==accepted_event[next_expected] || eg!==accepted_edges[next_expected]) begin errors=errors+1; $display("HB_ORDER index=%0d",next_expected); end
                    for(int c=0;c<16;c++) begin checks=checks+1; if(fg[c]!==fb[c]) begin errors=errors+1; $display("HB_FEATURE index=%0d channel=%0d",next_expected,c); end end
                    latency_g_sum=latency_g_sum+cycle-accepted_cycle[next_expected];
                    latency_b_sum=latency_b_sum+cycle-accepted_cycle[next_expected];
                    if(cycle-accepted_cycle[next_expected]<latency_g_min) latency_g_min=cycle-accepted_cycle[next_expected];
                    if(cycle-accepted_cycle[next_expected]>latency_g_max) latency_g_max=cycle-accepted_cycle[next_expected];
                    if(cycle-accepted_cycle[next_expected]<latency_b_min) latency_b_min=cycle-accepted_cycle[next_expected];
                    if(cycle-accepted_cycle[next_expected]>latency_b_max) latency_b_max=cycle-accepted_cycle[next_expected];
                    next_expected=next_expected+1;
                end
                outputs_g=outputs_g+1;
                outputs_b=outputs_b+1;
            end
        end
    end

    task automatic send_event(input integer channel,input bit last,input bit connect_neighbor,input integer slot,input integer ident);
        begin
            while(!rg || !rb) @(negedge clk);
            @(negedge clk);
            in_event='0; in_event.t=20'(ident*100); in_event.f=10'(channel); in_event.is_last=last; in_event.valid=1;
            in_edges='0;
            if(connect_neighbor) begin in_edges[slot].is_connected=1; in_edges[slot].dt=20'(900+ident); end
            for(int c=0;c<8;c++) inf[c]=8'(ident*17+c*29);
            @(negedge clk); in_event.valid=0; in_edges='0;
            while(outputs_g < accepted-aborted) @(negedge clk);
        end
    endtask

    initial begin
        in_event='0; in_edges='0; foreach(inf[c]) inf[c]=0;
        repeat(3) @(negedge clk); reset=0;
        send_event(0,0,0,0,1);             // minimum channel
        send_event(699,1,0,0,2);           // maximum channel and sample clear

        // Hold valid through busy and the first ready cycle. The engine must
        // accept one second transaction when ready returns, with no loss.
        while(!rg || !rb) @(negedge clk);
        @(negedge clk); in_event='0; in_event.t=20'd300; in_event.f=10'd300; in_event.valid=1; in_event.is_last=1;
        in_edges='0; foreach(inf[c]) inf[c]=8'(c*23+9);
        @(posedge clk); #1; // first acceptance and NBA-updated busy state
        while(!rg || !rb) @(negedge clk);
        @(posedge clk); // second acceptance, still held valid on this edge
        @(negedge clk); in_event.valid=0;
        while(outputs_g<accepted-aborted) @(negedge clk);

        // Active reset aborts one accepted transaction in both engines.
        while(!rg || !rb) @(negedge clk);
        @(negedge clk); in_event='0; in_event.f=10'd50; in_event.valid=1; in_event.is_last=0;
        in_edges='0; in_edges[20].is_connected=1; in_edges[20].dt=20'd4000;
        @(posedge clk); @(negedge clk); in_event.valid=0;
        repeat(3) @(negedge clk); reset=1;
        repeat(2) @(negedge clk); reset=0;
        send_event(50,0,0,0,7);

        // Seed an old address, then clear at the sample boundary. The next
        // connected edge points at stale payload, which validity must reject.
        send_event(50,0,0,0,8);
        send_event(60,1,1,20,9);
        send_event(60,1,1,20,10);

        // Idle reset must not generate an output or lose later traffic.
        repeat(2) @(negedge clk); reset=1; repeat(2) @(negedge clk); reset=0;
        send_event(250,1,0,0,11);
        repeat(3) @(negedge clk);
        if(accepted !== outputs_g+aborted || accepted !== outputs_b+aborted) begin errors=errors+1; $display("HB_COUNT accepted=%0d gold=%0d bram=%0d aborted=%0d",accepted,outputs_g,outputs_b,aborted); end
        if(errors) $fatal(1,"handshake regression failed");
        $display("INT8_BRAM_HANDSHAKE accepted=%0d completed=%0d aborted=%0d outputs_original=%0d outputs_experimental=%0d checks=%0d errors=%0d latency_original_min=%0d max=%0d avg=%0.2f latency_experimental_min=%0d max=%0d avg=%0.2f acceptance_interval_avg=%0.2f",
            accepted,outputs_g,aborted,outputs_g,outputs_b,checks,errors,latency_g_min,latency_g_max,real'(latency_g_sum)/outputs_g,latency_b_min,latency_b_max,real'(latency_b_sum)/outputs_b,accepted>1?real'(interval_sum)/(accepted-1):0.0);
        done=1; $finish;
    end
    initial begin #500000000; if(!done)$fatal(1,"handshake watchdog"); end
endmodule
