`timescale 1ns / 1ps
import graph_pkg::*;

module tb_feature_gen_tiny_absolute;
    logic clk = 0;
    logic reset = 1;
    event_type in_event, out_event;
    edge_type [MAX_EDGES-1:0] in_edges, out_edges;
    logic [15:0] t_feature, f_feature;
    logic busy;
    integer checks = 0;
    integer errors = 0;
    integer cycle_count = 0;

    always #5 clk = ~clk;
    always @(posedge clk) cycle_count <= cycle_count + 1;

    feature_gen_tiny_absolute dut (
        .clk(clk), .reset(reset), .in_event(in_event), .in_edges(in_edges),
        .out_event(out_event), .out_edges(out_edges),
        .t_feature(t_feature), .f_feature(f_feature), .busy(busy)
    );

    task automatic clear_edges;
        for (int s = 0; s < MAX_EDGES; s++) in_edges[s] = '0;
    endtask

    task automatic submit_and_check(
        input logic [19:0] timestamp,
        input logic [9:0] channel,
        input logic last_event,
        input logic [15:0] expected_t,
        input logic [15:0] expected_f,
        input integer expected_mean_t,
        input integer expected_mean_f
    );
        integer timeout;
        begin
            @(negedge clk);
            in_event = '0;
            in_event.t = timestamp;
            in_event.f = channel;
            in_event.is_last = last_event;
            in_event.valid = 1'b1;
            checks++;
            if (busy !== 1'b0) begin errors++; $display("not ready before accept"); end
            @(negedge clk);
            in_event = '0;
            checks++;
            if (busy !== 1'b1) begin errors++; $display("busy not asserted after accept"); end
            timeout = 0;
            while (out_event.valid !== 1'b1) begin
                @(negedge clk);
                timeout++;
                if (timeout > 80) $fatal(1, "absolute feature output timeout");
            end
            checks += 4;
            if (t_feature !== expected_t) begin
                errors++; $display("time feature expected=%0d got=%0d", expected_t, t_feature);
            end
            if (f_feature !== expected_f) begin
                errors++; $display("channel feature expected=%0d got=%0d", expected_f, f_feature);
            end
            if (out_event.t !== timestamp || out_event.f !== channel ||
                out_event.is_last !== last_event || out_event.valid !== 1'b1) begin
                errors++; $display("event forwarding mismatch");
            end
            if (int'(dut.mean_t) !== expected_mean_t || int'(dut.mean_f) !== expected_mean_f) begin
                errors++;
                $display("mean mismatch expected=(%0d,%0d) got=(%0d,%0d)",
                         expected_mean_t, expected_mean_f, dut.mean_t, dut.mean_f);
            end
            @(negedge clk);
            checks++;
            if (busy !== 1'b0) begin errors++; $display("busy did not clear after output"); end
        end
    endtask

    initial begin
        in_event = '0;
        clear_edges();
        repeat (3) @(negedge clk);
        reset = 0;

        // Three connected sources reconstruct to (99000,200), (96000,220),
        // and (99500,140), with means (98167,187).
        in_edges[0].dt = 16'd1000; in_edges[0].is_connected = 1;
        in_edges[2].dt = 16'd4000; in_edges[2].is_connected = 1;
        in_edges[15].dt = 16'd500; in_edges[15].is_connected = 1;
        submit_and_check(20'd100000, 10'd200, 1'b0, 16'd6433, 16'd17507, 98167, 187);

        // Empty-neighbour output is exactly the historical zero feature.
        clear_edges();
        submit_and_check(20'd123456, 10'd444, 1'b0, 16'd0, 16'd0, 0, 0);

        // Minimum and maximum legal source-channel addresses through slots
        // 11 (-100) and 10 (+100), respectively.
        clear_edges();
        in_edges[11].dt = 16'd10000; in_edges[11].is_connected = 1;
        submit_and_check(20'd10000, 10'd100, 1'b0, 16'd0, 16'd0, 0, 0);
        clear_edges();
        in_edges[10].dt = 16'd0; in_edges[10].is_connected = 1;
        submit_and_check(20'd1000000, 10'd599, 1'b1, 16'd65535, 16'd65441, 1000000, 699);

        // All 21 edge slots; timestamp sum exceeds 2^24 and exercises 25-bit
        // accumulation. Slot ordering must match edges_gen_tiny.
        clear_edges();
        for (int s = 0; s < MAX_EDGES; s++) begin
            in_edges[s].dt = 16'(s * 31);
            in_edges[s].is_connected = 1'b1;
        end
        submit_and_check(20'd1000000, 10'd350, 1'b0, 16'd65515, 16'd32768, 999690, 350);

        // Known nearest-even Q16 boundary: the exact rational RTL result is
        // 623 here; checkpoint PyTorch float32 preprocessing returns 624.
        clear_edges();
        in_edges[0].dt = 16'd10486; in_edges[0].is_connected = 1'b1;
        submit_and_check(20'd20000, 10'd200, 1'b0, 16'd623, 16'd18724, 9514, 200);

        // Reset while a transaction is active must cancel it and clear sums.
        clear_edges();
        in_edges[1].dt = 16'd10; in_edges[1].is_connected = 1'b1;
        @(negedge clk); in_event.t=20'd50000; in_event.f=10'd250; in_event.valid=1;
        @(negedge clk); in_event='0; repeat (3) @(negedge clk);
        if (!busy) begin errors++; $display("active reset setup failed"); end
        reset = 1; @(negedge clk); reset = 0;
        clear_edges();
        submit_and_check(20'd900, 10'd300, 1'b0, 16'd0, 16'd0, 0, 0);

        $display("ABSOLUTE_FEATURE checks=%0d errors=%0d", checks, errors);
        if (errors) $fatal(1, "absolute feature test failed");
        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "absolute feature watchdog");
    end
endmodule
