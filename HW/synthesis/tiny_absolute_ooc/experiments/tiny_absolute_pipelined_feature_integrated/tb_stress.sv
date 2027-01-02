`timescale 1ns/1ps
import graph_pkg::*;

module stress_driver #(parameter int OPT=0, parameter string W1="",W2="",W3="",W4="")(output bit done);
    logic clk=0,reset=1,ready,busy,pv,pr=0,pe;
    always #5 clk=~clk;
    event_type src='0,e1,e2,e3,e4;
    edge_type [20:0] d1,d2,d3,d4;
    logic [7:0] v1[0:7],v2[0:15],v3[0:31],v4[0:63],pool[0:63];
    if (OPT) begin : impl
        accelerator_c5 #(W1,W2,W3,W4) dut(clk,reset,src,ready,busy,e1,e2,e3,e4,
            d1,d2,d3,d4,v1,v2,v3,v4,pv,pr,pe,pool);
        wire mean_active=dut.conv1_stage.graph.u_feature_gen.mean_pipe.s2_valid;
        wire norm_active=dut.conv1_stage.graph.u_feature_gen.normalize_pipe.s2_valid;
        wire mean_valid=dut.conv1_stage.graph.u_feature_gen.mean_out_valid;
        wire norm_valid=dut.conv1_stage.graph.u_feature_gen.normalize_out_valid;
    end else begin : impl
        tiny_graph_pool_absolute_pipelined_pool #(W1,W2,W3,W4) dut(clk,reset,src,ready,busy,e1,e2,e3,e4,
            d1,d2,d3,d4,v1,v2,v3,v4,pv,pr,pe,pool);
        wire mean_active=dut.conv1_stage.graph.u_feature_gen.state==2;
        wire norm_active=dut.conv1_stage.graph.u_feature_gen.state==3;
        wire mean_valid=mean_active;
        wire norm_valid=norm_active;
    end
    wire [511:0] packed_pool;
    for (genvar k=0;k<64;k++) assign packed_pool[8*k+:8]=pool[k];
    logic [31:0] ev[0:31],ft[0:31];
    logic [356:0] ed[0:31];
    logic [63:0] r1[0:31];
    logic [127:0] r2[0:31];
    logic [255:0] r3[0:31];
    logic [511:0] r4[0:31],rp[0:4],held;
    integer accepted=0,completed=0,aborted=0,finals=0,transfers=0,discarded=0;
    integer cycles=0,active=0,held_cycles=0,stalls=0,idx,phase=0,offer,which;
    integer start,valid_at,transfer_at,released,degree,maxima=0,isolated=0;
    bit pending=0,blocked=0,holding=0;
    event_type saved;
    string base,layers,pools,path;
    always @(posedge clk) begin
        cycles++;
        if (cycles>250000) $fatal(1,"stress watchdog");
        if (done) begin
            if (pv || e4.valid || !ready) $fatal(1,"post-test drain");
        end else if (reset) begin
            if (ready!==0 || pv!==0) $fatal(1,"reset interface");
            if (phase!=0) aborted++;
            if (pending) discarded++;
            pending=0; phase=0; blocked=0; holding=0;
        end else begin
            active++;
            if ($isunknown({ready,busy,pv,pe,e1.valid,e2.valid,e3.valid,e4.valid,
                impl.dut.conv1_stage.graph_event.valid,impl.dut.conv1_stage.graph.edge_event.valid}) ||
                pe || ready==busy || (ready && (phase!=0 || pending))) $fatal(1,"control");
            if (blocked && saved!==src) $fatal(1,"producer changed");
            blocked=src.valid && !ready; saved=src;
            if (blocked) stalls++;
            if (holding && (!pv || packed_pool!==held)) $fatal(1,"unstable sink");
            if (src.valid && ready) begin
                idx=offer; start=cycles;
                if (src!==ev[idx] || phase!=0) $fatal(1,"accept");
                accepted++; phase=1;
                if (src.is_last) begin finals++; pending=1; end
            end
            if (impl.dut.conv1_stage.graph.edge_event.valid) begin
                if (phase!=1) $fatal(1,"edge");
                phase=2;
            end
            if (impl.dut.conv1_stage.graph_event.valid) begin
                if (phase!=2 || impl.dut.conv1_stage.graph_event!==ev[idx] ||
                    impl.dut.conv1_stage.graph_edges!==ed[idx] ||
                    {impl.dut.conv1_stage.graph_t_feature,impl.dut.conv1_stage.graph_f_feature}!==ft[idx])
                    $fatal(1,"graph");
                degree=0;
                for(int k=0;k<21;k++) degree+=ed[idx][17*k];
                if (degree==0) isolated++;
                if (degree==21) maxima++;
                phase=3;
            end
            if (e1.valid) begin
                if (phase!=3 || e1!==ev[idx] || d1!==ed[idx]) $fatal(1,"stage 1");
                for(int c=0;c<8;c++)
                    if (v1[c]!==r1[idx][8*c+:8]) $fatal(1,"value 1");
                phase=4;
            end
            if (e2.valid) begin
                if (phase!=4 || e2!==ev[idx] || d2!==ed[idx]) $fatal(1,"stage 2");
                for(int c=0;c<16;c++)
                    if (v2[c]!==r2[idx][8*c+:8]) $fatal(1,"value 2");
                phase=5;
            end
            if (e3.valid) begin
                if (phase!=5 || e3!==ev[idx] || d3!==ed[idx]) $fatal(1,"stage 3");
                for(int c=0;c<32;c++)
                    if (v3[c]!==r3[idx][8*c+:8]) $fatal(1,"value 3");
                phase=6;
            end
            if (e4.valid) begin
                if (phase!=6 || e4!==ev[idx] || d4!==ed[idx]) $fatal(1,"stage 4");
                for(int c=0;c<64;c++)
                    if (v4[c]!==r4[idx][8*c+:8]) $fatal(1,"value 4");
                phase=0;
            end
            if (e4.valid) completed++;
            if (pv) begin
                if (!pending || phase!=0 || packed_pool!==rp[which]) $fatal(1,"pool");
                if (!holding) valid_at=cycles;
                if (pr) begin
                    transfers++; pending=0; transfer_at=cycles;
                end else held_cycles++;
            end
            holding=pv && !pr;
            held=packed_pool;
        end
    end

    // All stimulus changes on falling edges.
    task automatic send(input integer id);
        offer=id; src=ev[id];
        do @(posedge clk); while (!ready);
        @(negedge clk); src='0;
    endtask
    task automatic clear_dut;
        reset=1; src='0; pr=0;
        repeat(3) @(negedge clk);
        if ({e1.valid,e2.valid,e3.valid,e4.valid,impl.dut.conv1_stage.graph_event.valid,
            impl.dut.conv1_stage.graph.edge_event.valid,impl.mean_valid,
            impl.norm_valid}!==8'b0) $fatal(1,"stale valid");
        reset=0; released=cycles;
    endtask
    task automatic wait_target(input integer target);
        case (target)
          0: repeat(4) @(negedge clk);
          1: while (!impl.dut.conv1_stage.graph.edge_busy) @(negedge clk);
          2: while (!(impl.dut.conv1_stage.graph.u_feature_gen.state==1 &&
                      impl.dut.conv1_stage.graph.u_feature_gen.counter==10)) @(negedge clk);
          3: while (!impl.mean_active) @(negedge clk);
          4: while (!impl.norm_active) @(negedge clk);
          5: while (impl.dut.conv1_stage.graph.u_feature_gen.state!=(OPT ? 5 : 4)) @(negedge clk);
          6: while (!impl.dut.conv1_stage.conv_busy) @(negedge clk);
          7: while (!impl.dut.conv2_stage.s2_valid) @(negedge clk);
          8: while (!impl.dut.conv3_stage.s2_valid) @(negedge clk);
          9: while (!impl.dut.conv4_stage.s2_valid) @(negedge clk);
          10: while (impl.dut.pool_stage.count!=1) @(negedge clk);
          11: while (!impl.dut.pool_stage.divider_out_valid) @(negedge clk);
          12: begin
              while (!pv) @(negedge clk);
              repeat(9) @(negedge clk);
          end
        endcase
        $display("TARGET opt=%0d id=%0d phase=%0d pending=%0d cycle=%0d",OPT,target,phase,pending,cycles);
    endtask
    initial begin
        if (!$value$plusargs("BASE=%s",base)||!$value$plusargs("REFS=%s",layers)||
            !$value$plusargs("POOL=%s",pools)) $fatal(1,"args");
        path={base,"/events.mem"}; $readmemh(path,ev);
        path={base,"/features.mem"}; $readmemh(path,ft);
        path={base,"/edges.mem"}; $readmemh(path,ed);
        path={base,"/integer.mem"}; $readmemh(path,r1);
        path={layers,"/conv2.mem"}; $readmemh(path,r2);
        path={layers,"/conv3.mem"}; $readmemh(path,r3);
        path={layers,"/conv4.mem"}; $readmemh(path,r4);
        path={pools,"/pooled.mem"}; $readmemh(path,rp);
        @(negedge clk); clear_dut();
        for(int probe=0;probe<=12;probe++) begin
            which=3; pr=0;
            if (probe>=11) begin
                which=1; send(24); send(25);
            end else if (probe>0) send(0);
            wait_target(probe);
            clear_dut();
            which=3; pr=1;
            if (!ready) begin
                #1;
                if (!ready) $fatal(1,"no reset recovery");
            end
            send(28);
            while (pending) @(negedge clk);
            $display("RECOVERY opt=%0d id=%0d accept=%0d valid=%0d transfer=%0d",OPT,probe,
                start-released,valid_at-start,transfer_at-start);
        end
        if (aborted!=9 || discarded!=2 || transfers!=13) $fatal(1,"reset counts");
        which=0; pr=0;
        // Keep the next input asserted while the previous sample waits at the sink.
        fork
            begin
                for(int i=0;i<32;i++) begin
                    if (i==2 || i==27) begin
                        while (!ready) @(negedge clk);
                        repeat(7) @(negedge clk);
                    end
                    send(i);
                end
            end
            begin
                for(int sample_id=0;sample_id<5;sample_id++) begin
                    while (!pv) @(negedge clk);
                    repeat(11+sample_id) @(negedge clk);
                    pr=1; @(negedge clk); pr=0;
                    $display("HOLD opt=%0d sample=%0d valid=%0d transfer=%0d",OPT,sample_id,valid_at-start,transfer_at-start);
                    which++;
                end
            end
        join
        repeat(100) @(negedge clk);
        if (accepted!=59 || completed!=50 || accepted!=completed+aborted ||
            finals!=20 || transfers!=18 || finals!=transfers+discarded ||
            held_cycles!=74 || !stalls || !maxima || !isolated || pending || phase!=0 || !ready)
            $fatal(1,"accounting accepted=%d completed=%d held=%d",accepted,completed,held_cycles);
        $display("STRESS opt=%0d accepted=%0d completed=%0d aborted=%0d finals=%0d transferred=%0d discarded=%0d active=%0d stalled=%0d held=%0d isolated=%0d maximum=%0d",OPT,
            accepted,completed,aborted,finals,transfers,discarded,active,stalls,held_cycles,isolated,maxima);
        done=1;
    end
endmodule

module tb_stress #(parameter string W1="",W2="",W3="",W4="");
    wire p,q;
    stress_driver #(0,W1,W2,W3,W4) protected_lane(p);
    stress_driver #(1,W1,W2,W3,W4) optimized_lane(q);
    initial begin
        wait(p&&q);
        $display("C5_PASS stress errors=0");
        $finish;
    end
endmodule
