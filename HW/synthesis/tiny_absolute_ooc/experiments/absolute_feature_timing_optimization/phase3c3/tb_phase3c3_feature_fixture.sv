`timescale 1ns/1ps
import graph_pkg::*;
module tb_phase3c3_feature_fixture;
    localparam integer MAX_EVENTS=11273;
    logic clk=0, reset=1;
    event_type base_in='0, pipe_in='0;
    edge_type [MAX_EDGES-1:0] base_edges_in='0, pipe_edges_in='0;
    event_type base_out, pipe_out;
    edge_type [MAX_EDGES-1:0] base_edges_out, pipe_edges_out;
    logic [15:0] base_t,base_f,pipe_t,pipe_f;
    logic base_busy,pipe_busy;
    logic [31:0] events[0:MAX_EVENTS-1], refs[0:MAX_EVENTS-1];
    logic [31:0] protected_capture[0:MAX_EVENTS-1];
    edge_type [MAX_EDGES-1:0] edge_refs[0:MAX_EVENTS-1];
    integer n,base_send=0,pipe_send=0,base_accept=0,pipe_accept=0;
    integer base_done=0,pipe_done=0,errors=0,scalar_checks=0,vector_checks=0;
    integer cycle_count=0,base_last_accept=-1,pipe_last_accept=-1;
    integer base_min_accept=999999,pipe_min_accept=999999;
    integer base_min_lat=999999,base_max_lat=0,base_lat_sum=0;
    integer pipe_min_lat=999999,pipe_max_lat=0,pipe_lat_sum=0;
    integer base_accept_cycle[0:MAX_EVENTS-1],pipe_accept_cycle[0:MAX_EVENTS-1];
    integer i,idx,edges_total=0,zero_neighbors=0,max_neighbors=0,neighbors;
    string dir,out_path;
    integer capture_fd;

    always #5 clk=~clk;
    feature_gen_tiny_absolute base_dut(.clk,.reset,.in_event(base_in),.in_edges(base_edges_in),
      .out_event(base_out),.out_edges(base_edges_out),.t_feature(base_t),.f_feature(base_f),.busy(base_busy));
    feature_gen_tiny_absolute_pipelined pipe_dut(.clk,.reset,.in_event(pipe_in),.in_edges(pipe_edges_in),
      .out_event(pipe_out),.out_edges(pipe_edges_out),.t_feature(pipe_t),.f_feature(pipe_f),.busy(pipe_busy));

    always @(negedge clk) begin
        if (reset) begin base_in='0; pipe_in='0; base_edges_in='0; pipe_edges_in='0; end
        else begin
            base_in='0; base_edges_in='0;
            if (!base_busy && base_send<n) begin base_in=event_type'(events[base_send]); base_edges_in=edge_refs[base_send]; end
            pipe_in='0; pipe_edges_in='0;
            if (!pipe_busy && pipe_send<n) begin pipe_in=event_type'(events[pipe_send]); pipe_edges_in=edge_refs[pipe_send]; end
        end
    end

    always @(posedge clk) begin
        cycle_count=cycle_count+1;
        if (!reset && base_in.valid && !base_busy) begin
            base_accept_cycle[base_send]=cycle_count;
            if(base_last_accept>=0 && cycle_count-base_last_accept<base_min_accept) base_min_accept=cycle_count-base_last_accept;
            base_last_accept=cycle_count; base_send=base_send+1; base_accept=base_accept+1;
        end
        if (!reset && pipe_in.valid && !pipe_busy) begin
            pipe_accept_cycle[pipe_send]=cycle_count;
            if(pipe_last_accept>=0 && cycle_count-pipe_last_accept<pipe_min_accept) pipe_min_accept=cycle_count-pipe_last_accept;
            pipe_last_accept=cycle_count; pipe_send=pipe_send+1; pipe_accept=pipe_accept+1;
        end
        #1;
        if (!reset && base_out.valid) begin
            idx=base_done;
            if(idx>=n) begin errors=errors+1; $display("fixture extra protected output"); end
            else begin
                if(base_out !== event_type'(events[idx]) || base_edges_out !== edge_refs[idx]) begin errors=errors+1; $display("protected metadata/edges mismatch event=%0d",idx); end
                if({base_t,base_f} !== refs[idx]) begin errors=errors+1; $display("protected reference mismatch event=%0d",idx); end
                protected_capture[idx]={base_t,base_f};
                base_lat_sum=base_lat_sum+cycle_count-base_accept_cycle[idx];
                if(cycle_count-base_accept_cycle[idx]<base_min_lat) base_min_lat=cycle_count-base_accept_cycle[idx];
                if(cycle_count-base_accept_cycle[idx]>base_max_lat) base_max_lat=cycle_count-base_accept_cycle[idx];
                vector_checks=vector_checks+1; scalar_checks=scalar_checks+2; base_done=base_done+1;
            end
        end
        if (!reset && pipe_out.valid) begin
            idx=pipe_done;
            if(idx>=n) begin errors=errors+1; $display("fixture extra experimental output"); end
            else begin
                if(pipe_out !== event_type'(events[idx]) || pipe_edges_out !== edge_refs[idx]) begin errors=errors+1; $display("experimental metadata/edges mismatch event=%0d",idx); end
                if({pipe_t,pipe_f} !== refs[idx]) begin errors=errors+1; $display("experimental reference mismatch event=%0d expected=%h got=%h",idx,refs[idx],{pipe_t,pipe_f}); end
                if({pipe_t,pipe_f} !== protected_capture[idx]) begin errors=errors+1; $display("A/B feature mismatch event=%0d",idx); end
                $fdisplay(capture_fd,"%08x",{pipe_t,pipe_f});
                pipe_lat_sum=pipe_lat_sum+cycle_count-pipe_accept_cycle[idx];
                if(cycle_count-pipe_accept_cycle[idx]<pipe_min_lat) pipe_min_lat=cycle_count-pipe_accept_cycle[idx];
                if(cycle_count-pipe_accept_cycle[idx]>pipe_max_lat) pipe_max_lat=cycle_count-pipe_accept_cycle[idx];
                vector_checks=vector_checks+2; scalar_checks=scalar_checks+4; pipe_done=pipe_done+1;
            end
        end
    end

    initial begin
        if(!$value$plusargs("DIR=%s",dir)) $fatal(1,"missing +DIR");
        if(!$value$plusargs("N=%d",n)) $fatal(1,"missing +N");
        if(!$value$plusargs("OUT=%s",out_path)) $fatal(1,"missing +OUT");
        if(n<1 || n>MAX_EVENTS) $fatal(1,"fixture count outside TB capacity");
        $readmemh({dir,"/events.mem"},events,0,n-1);
        $readmemh({dir,"/edges.mem"},edge_refs,0,n-1);
        $readmemh({dir,"/features.mem"},refs,0,n-1);
        capture_fd=$fopen(out_path,"w"); if(!capture_fd) $fatal(1,"cannot open feature capture");
        for(i=0;i<n;i=i+1) begin
            base_accept_cycle[i]=0; pipe_accept_cycle[i]=0; neighbors=0;
            for(integer s=0;s<MAX_EDGES;s=s+1) if(edge_refs[i][s].is_connected) neighbors=neighbors+1;
            edges_total=edges_total+neighbors;
            if(neighbors==0) zero_neighbors=zero_neighbors+1;
            if(neighbors>max_neighbors) max_neighbors=neighbors;
        end
        repeat(3) @(posedge clk); @(negedge clk); reset=0;
        wait(base_done==n && pipe_done==n);
        repeat(3) @(posedge clk); $fclose(capture_fd);
        if(base_accept!=n || pipe_accept!=n || base_done!=n || pipe_done!=n) begin errors=errors+1; $display("fixture accounting error"); end
        if(errors) $fatal(1,"PHASE3C3_FEATURE_FAIL errors=%0d",errors);
        $display("PHASE3C3_FEATURE_PASS events=%0d edges=%0d zero_neighbors=%0d max_neighbors=%0d accepted_protected=%0d completed_protected=%0d accepted_experimental=%0d completed_experimental=%0d protected_scalar_ref_checks=%0d experimental_scalar_ref_checks=%0d ab_scalar_checks=%0d metadata_edge_reference_records=%0d protected_latency_avg=%0f min=%0d max=%0d experimental_latency_avg=%0f min=%0d max=%0d protected_accept_ii=%0d experimental_accept_ii=%0d errors=0",
          n,edges_total,zero_neighbors,max_neighbors,base_accept,base_done,pipe_accept,pipe_done,n*2,n*2,n*2,n*2,
          real'(base_lat_sum)/n,base_min_lat,base_max_lat,real'(pipe_lat_sum)/n,pipe_min_lat,pipe_max_lat,base_min_accept,pipe_min_accept);
        $finish;
    end
    initial begin #200000000; $fatal(1,"Phase 3C.3 feature fixture watchdog"); end
endmodule
