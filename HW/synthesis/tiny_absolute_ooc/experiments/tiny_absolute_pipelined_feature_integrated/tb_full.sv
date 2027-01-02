`timescale 1ns/1ps
import graph_pkg::*;

// Each instance has its own producer, reference cursors and always-ready sink.
// Timing fields are sampled before NBA updates on rising edges.
module full_driver #(parameter int OPT=0, parameter string W1="",W2="",W3="",W4="")
    (input logic clk,output bit done);
    logic reset=1,ready,busy,pv,pe,edge_valid;
    event_type src='0,g,e1,e2,e3,e4;
    edge_type [20:0] ge,d1,d2,d3,d4;
    logic [31:0] gf;
    logic [7:0] v1[0:7],v2[0:15],v3[0:31],v4[0:63],pool[0:63];
    if (OPT) begin
        accelerator_c5 #(W1,W2,W3,W4) dut(clk,reset,src,ready,busy,e1,e2,e3,e4,
            d1,d2,d3,d4,v1,v2,v3,v4,pv,1'b1,pe,pool);
        assign edge_valid=dut.conv1_stage.graph.edge_event.valid;
        assign g=dut.conv1_stage.graph_event;
        assign ge=dut.conv1_stage.graph_edges;
        assign gf={dut.conv1_stage.graph_t_feature,dut.conv1_stage.graph_f_feature};
    end else begin
        tiny_graph_pool_absolute_pipelined_pool #(W1,W2,W3,W4) dut(clk,reset,src,ready,busy,e1,e2,e3,e4,
            d1,d2,d3,d4,v1,v2,v3,v4,pv,1'b1,pe,pool);
        assign edge_valid=dut.conv1_stage.graph.edge_event.valid;
        assign g=dut.conv1_stage.graph_event;
        assign ge=dut.conv1_stage.graph_edges;
        assign gf={dut.conv1_stage.graph_t_feature,dut.conv1_stage.graph_f_feature};
    end
    logic [31:0] ev[0:11999],ft[0:11999];
    logic [356:0] ed[0:11999];
    logic [63:0] r1[0:11999],a1;
    logic [127:0] r2[0:11999],a2;
    logic [255:0] r3[0:11999],a3;
    logic [511:0] r4[0:11999],rp[0:31],a4,ap;
    integer n,s,fd,pfd,cycle=0,i=0,j=0,phase=0,first,mid,graph,c1,c2,c3,stalls=0;
    string base,dir,layers,pools,path;
    initial begin
        if (!$value$plusargs("BASE=%s",base)||!$value$plusargs("OUT=%s",dir)||
            !$value$plusargs("REFS=%s",layers)||!$value$plusargs("POOL=%s",pools)||
            !$value$plusargs("N=%d",n)||!$value$plusargs("S=%d",s)) $fatal(1,"args");
        path={base,"/events.mem"}; $readmemh(path,ev,0,n-1);
        path={base,"/features.mem"}; $readmemh(path,ft,0,n-1);
        path={base,"/edges.mem"}; $readmemh(path,ed,0,n-1);
        path={base,"/integer.mem"}; $readmemh(path,r1,0,n-1);
        path={layers,"/conv2.mem"}; $readmemh(path,r2,0,n-1);
        path={layers,"/conv3.mem"}; $readmemh(path,r3,0,n-1);
        path={layers,"/conv4.mem"}; $readmemh(path,r4,0,n-1);
        path={pools,"/pooled.mem"}; $readmemh(path,rp,0,s-1);
        path=$sformatf("%s/events%0d.txt",dir,OPT); fd=$fopen(path,"w");
        path=$sformatf("%s/pool%0d.mem",dir,OPT); pfd=$fopen(path,"w");
        if (!fd || !pfd) $fatal(1,"capture");
        repeat(4) @(negedge clk);
        reset=0; src=ev[0];
        while (j<s) begin
            @(posedge clk); cycle++;
            if (cycle>n*5000 || $isunknown({ready,busy,edge_valid,g.valid,e1.valid,e2.valid,e3.valid,e4.valid,pv,pe})
                || busy==ready || pe || (ready && phase!=0)) $fatal(1,"control opt=%d event=%d phase=%d",OPT,i,phase);
            if (src.valid && !ready) stalls++;
            case ({src.valid && ready,edge_valid,g.valid,e1.valid,e2.valid,e3.valid,e4.valid,pv})
              8'h00: ;
              8'h80: begin
                if (phase!=0 || i>=n || src!==ev[i]) $fatal(1,"input %d",i);
                first=cycle; phase=1;
              end
              8'h40: begin
                if (phase!=1) $fatal(1,"edge %d",i);
                mid=cycle; phase=2;
              end
              8'h20: begin
                if (phase!=2 || g!==ev[i] || ge!==ed[i] || gf!==ft[i]) $fatal(1,"graph %d",i);
                graph=cycle; phase=3;
                $fwrite(fd,"%08x %090x %08x ",g,ge,gf);
              end
              8'h10: begin
                for(int k=0;k<8;k++) a1[k*8+:8]=v1[k];
                if (phase!=3 || e1!==ev[i] || d1!==ed[i] || a1!==r1[i]) $fatal(1,"conv1 %d",i);
                c1=cycle; phase=4;
                $fwrite(fd,"%08x %090x %016x ",e1,d1,a1);
              end
              8'h08: begin
                for(int k=0;k<16;k++) a2[k*8+:8]=v2[k];
                if (phase!=4 || e2!==ev[i] || d2!==ed[i] || a2!==r2[i]) $fatal(1,"conv2 %d",i);
                c2=cycle; phase=5;
                $fwrite(fd,"%08x %090x %032x ",e2,d2,a2);
              end
              8'h04: begin
                for(int k=0;k<32;k++) a3[k*8+:8]=v3[k];
                if (phase!=5 || e3!==ev[i] || d3!==ed[i] || a3!==r3[i]) $fatal(1,"conv3 %d",i);
                c3=cycle; phase=6;
                $fwrite(fd,"%08x %090x %064x ",e3,d3,a3);
              end
              8'h02: begin
                for(int k=0;k<64;k++) a4[k*8+:8]=v4[k];
                if (phase!=6 || e4!==ev[i] || d4!==ed[i] || a4!==r4[i]) $fatal(1,"conv4 %d",i);
                $fwrite(fd,"%08x %090x %0128x %0d %0d %0d %0d %0d %0d %0d ",
                    e4,d4,a4,first,mid,graph,c1,c2,c3,cycle);
                if (e4.is_last) phase=7;
                else begin phase=0; $fdisplay(fd,"0"); end
                i++;
              end
              8'h01: begin
                for(int k=0;k<64;k++) ap[k*8+:8]=pool[k];
                if (phase!=7 || ap!==rp[j]) $fatal(1,"pool %d",j);
                $fdisplay(pfd,"%0128x",ap);
                $fdisplay(fd,"%0d",cycle);
                j++; phase=0;
              end
              default: $fatal(1,"overlap");
            endcase
            if (first==cycle) begin
                @(negedge clk);
                if (i+1<n) src=ev[i+1]; else src='0;
            end
        end
        if (i!=n || phase!=0) $fatal(1,"counts");
        repeat(12) begin
            @(posedge clk);
            if ({ready,busy,edge_valid,g.valid,e1.valid,e2.valid,e3.valid,e4.valid,pv,pe}!==10'b1000000000)
                $fatal(1,"drain");
        end
        $fclose(fd); $fclose(pfd);
        $display("FULL opt=%0d n=%0d s=%0d cycles=%0d stalls=%0d",OPT,i,j,cycle,stalls);
        done=1;
    end
endmodule

module tb_full #(parameter string W1="",W2="",W3="",W4="");
    logic clk=0,a,b;
    always #5 clk=~clk;
    full_driver #(0,W1,W2,W3,W4) p(clk,a);
    full_driver #(1,W1,W2,W3,W4) q(clk,b);
    initial begin
        wait(a&&b); $display("C5_PASS full errors=0"); $finish;
    end
endmodule
