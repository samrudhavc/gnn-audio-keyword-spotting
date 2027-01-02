`timescale 1ns/1ps
import graph_pkg::*;
module graph_driver #(parameter integer OPT=0)(input logic clk,output bit done);
    logic reset=1,ready,busy,edge_valid;
    event_type src='0,dst;
    edge_type [20:0] edges;
    logic [15:0] t,f;
    if (OPT) begin
        graph_c5 g(clk,reset,src,ready,busy,dst,edges,t,f);
        assign edge_valid=g.edge_event.valid;
    end else begin
        generate_graph_tiny_absolute g(clk,reset,src,ready,busy,dst,edges,t,f);
        assign edge_valid=g.edge_event.valid;
    end
    logic [31:0] ev[0:11999],ft[0:11999];
    logic [356:0] ed[0:11999];
    integer n,s,fd,i,k,accepted=0,completed=0,samples=0,connected=0,cycle=0,start,mid;
    string base,dir,path;
    initial begin
        if (!$value$plusargs("BASE=%s",base)||!$value$plusargs("OUT=%s",dir)||
            !$value$plusargs("N=%d",n)||!$value$plusargs("S=%d",s)) $fatal(1,"args");
        path={base,"/events.mem"}; $readmemh(path,ev,0,n-1);
        path={base,"/features.mem"}; $readmemh(path,ft,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,ed,0,n-1);
        path=$sformatf("%s/g%0d.txt",dir,OPT);
        fd=$fopen(path,"w");
        if (!fd) $fatal(1,"capture");
        repeat(4) @(negedge clk);
        // Abort one transaction in the edge scan, then replay the whole fixture.
        reset=0; src=ev[0];
        @(posedge clk); if (!ready) $fatal(1,"probe");
        @(negedge clk); src='0;
        repeat(8) @(negedge clk);
        if (!busy || dst.valid) $fatal(1,"probe state");
        reset=1; repeat(2) @(negedge clk);
        reset=0; src=ev[0]; mid=-1;
        while (completed<n) begin
            @(posedge clk); cycle++;
            if (cycle>n*128 || $isunknown({ready,busy,dst.valid,edge_valid}) ||
                busy==ready || ready!=(accepted==completed)) $fatal(1,"graph control %d",cycle);
            if (src.valid && ready) begin
                if (src!==ev[accepted]) $fatal(1,"accept");
                start=cycle; accepted++;
            end
            if (edge_valid) begin
                if (mid!=-1 || accepted!=completed+1) $fatal(1,"edge pulse");
                mid=cycle;
            end
            if (dst.valid) begin
                i=completed;
                if (mid<0 || accepted!=i+1 || dst!==ev[i] || edges!==ed[i] ||
                    {t,f}!==ft[i] || $isunknown({dst,edges,t,f})) $fatal(1,"graph %d",i);
                for(k=0;k<21;k++) connected+=edges[k].is_connected;
                samples+=dst.is_last;
                $fdisplay(fd,"%08x %090x %08x %0d %0d %0d",dst,edges,{t,f},start,mid,cycle);
                completed++; mid=-1;
            end
            @(negedge clk);
            if (accepted<n) src=ev[accepted]; else src='0;
        end
        repeat(4) begin
            @(posedge clk);
            if (!ready || busy || dst.valid || edge_valid) $fatal(1,"tail");
        end
        if (samples!=s || accepted!=n) $fatal(1,"counts");
        $fclose(fd);
        $display("GRAPH opt=%0d n=%0d s=%0d connected=%0d cycles=%0d aborted=1",OPT,n,samples,connected,cycle);
        done=1;
    end
endmodule
module tb_graph;
    logic clk=0,a,b;
    always #5 clk=~clk;
    graph_driver #(0) p(clk,a);
    graph_driver #(1) q(clk,b);
    initial begin
        wait(a&&b); $display("C5_PASS graph errors=0"); $finish;
    end
endmodule
