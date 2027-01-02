`timescale 1ns / 1ps

// Exact bounded-denominator mean division for the Tiny absolute graph feature.
// Supported nonempty inputs: count in 1..21, sum_t <= count*1,000,000,
// sum_f <= count*699. Zero count returns zero means. Input valid is accepted
// every cycle (there is no backpressure); output latency is three registers.
module tiny_absolute_mean_reciprocal (
    input  logic        clk,
    input  logic        reset,
    input  logic        in_valid,
    input  logic [24:0] in_sum_t,
    input  logic [13:0] in_sum_f,
    input  logic [4:0]  in_count,
    input  logic [15:0] in_tag,
    output logic        out_valid,
    output logic [19:0] out_mean_t,
    output logic [9:0]  out_mean_f,
    output logic [24:0] out_quotient_t,
    output logic [13:0] out_quotient_f,
    output logic [4:0]  out_remainder_t,
    output logic [4:0]  out_remainder_f,
    output logic [15:0] out_tag
);
    function automatic logic [24:0] reciprocal_t(input logic [4:0] d);
        case (d)
            5'd2:  reciprocal_t = 25'd16777216;
            5'd3:  reciprocal_t = 25'd11184810;
            5'd4:  reciprocal_t = 25'd8388608;
            5'd5:  reciprocal_t = 25'd6710886;
            5'd6:  reciprocal_t = 25'd5592405;
            5'd7:  reciprocal_t = 25'd4793490;
            5'd8:  reciprocal_t = 25'd4194304;
            5'd9:  reciprocal_t = 25'd3728270;
            5'd10: reciprocal_t = 25'd3355443;
            5'd11: reciprocal_t = 25'd3050402;
            5'd12: reciprocal_t = 25'd2796202;
            5'd13: reciprocal_t = 25'd2581110;
            5'd14: reciprocal_t = 25'd2396745;
            5'd15: reciprocal_t = 25'd2236962;
            5'd16: reciprocal_t = 25'd2097152;
            5'd17: reciprocal_t = 25'd1973790;
            5'd18: reciprocal_t = 25'd1864135;
            5'd19: reciprocal_t = 25'd1766022;
            5'd20: reciprocal_t = 25'd1677721;
            5'd21: reciprocal_t = 25'd1597830;
            default: reciprocal_t = 25'd0;
        endcase
    endfunction

    function automatic logic [13:0] reciprocal_f(input logic [4:0] d);
        case (d)
            5'd2:  reciprocal_f = 14'd8192;
            5'd3:  reciprocal_f = 14'd5461;
            5'd4:  reciprocal_f = 14'd4096;
            5'd5:  reciprocal_f = 14'd3276;
            5'd6:  reciprocal_f = 14'd2730;
            5'd7:  reciprocal_f = 14'd2340;
            5'd8:  reciprocal_f = 14'd2048;
            5'd9:  reciprocal_f = 14'd1820;
            5'd10: reciprocal_f = 14'd1638;
            5'd11: reciprocal_f = 14'd1489;
            5'd12: reciprocal_f = 14'd1365;
            5'd13: reciprocal_f = 14'd1260;
            5'd14: reciprocal_f = 14'd1170;
            5'd15: reciprocal_f = 14'd1092;
            5'd16: reciprocal_f = 14'd1024;
            5'd17: reciprocal_f = 14'd963;
            5'd18: reciprocal_f = 14'd910;
            5'd19: reciprocal_f = 14'd862;
            5'd20: reciprocal_f = 14'd819;
            5'd21: reciprocal_f = 14'd780;
            default: reciprocal_f = 14'd0;
        endcase
    endfunction

    function automatic logic [49:0] multiply_25x25(
        input logic [24:0] a, input logic [24:0] b
    );
        logic [49:0] ae, be;
        begin
            ae = {25'd0, a};
            be = {25'd0, b};
            multiply_25x25 = ae * be;
        end
    endfunction

    function automatic logic [27:0] multiply_14x14(
        input logic [13:0] a, input logic [13:0] b
    );
        logic [27:0] ae, be;
        begin
            ae = {14'd0, a};
            be = {14'd0, b};
            multiply_14x14 = ae * be;
        end
    endfunction

    function automatic logic [29:0] multiply_25x5(
        input logic [24:0] a, input logic [4:0] b
    );
        logic [29:0] ae, be;
        begin
            ae = {5'd0, a};
            be = {25'd0, b};
            multiply_25x5 = ae * be;
        end
    endfunction

    function automatic logic [18:0] multiply_14x5(
        input logic [13:0] a, input logic [4:0] b
    );
        logic [18:0] ae, be;
        begin
            ae = {5'd0, a};
            be = {14'd0, b};
            multiply_14x5 = ae * be;
        end
    endfunction

    // Stage 1: capture adjusted nonnegative numerators, denominator, and the
    // table-selected floor reciprocal. The d=0/1 cases bypass the multiplier.
    logic        s1_valid;
    logic [24:0] s1_x_t, s1_recip_t;
    logic [13:0] s1_x_f, s1_recip_f;
    logic [4:0]  s1_count;
    logic [15:0] s1_tag;

    // Stage 2: exact-width unsigned reciprocal products.
    logic        s2_valid;
    logic [49:0] s2_product_t;
    logic [27:0] s2_product_f;
    logic [24:0] s2_x_t;
    logic [13:0] s2_x_f;
    logic [4:0]  s2_count;
    logic [15:0] s2_tag;

    logic [24:0] q0_t, q_t_corrected;
    logic [13:0] q0_f, q_f_corrected;
    logic [29:0] qd_t, residual_t_wide, residual_t_corrected;
    logic [18:0] qd_f, residual_f_wide, residual_f_corrected;

    always_comb begin
        q0_t = s2_product_t[49:25];
        q0_f = s2_product_f[27:14];
        qd_t = multiply_25x5(q0_t, s2_count);
        qd_f = multiply_14x5(q0_f, s2_count);
        residual_t_wide = {5'd0, s2_x_t} - qd_t;
        residual_f_wide = {5'd0, s2_x_f} - qd_f;
        q_t_corrected = q0_t;
        q_f_corrected = q0_f;
        residual_t_corrected = residual_t_wide;
        residual_f_corrected = residual_f_wide;
        if ((s2_count > 1) && (residual_t_wide >= {25'd0, s2_count})) begin
            q_t_corrected = q0_t + 25'd1;
            residual_t_corrected = residual_t_wide - {25'd0, s2_count};
        end
        if ((s2_count > 1) && (residual_f_wide >= {14'd0, s2_count})) begin
            q_f_corrected = q0_f + 14'd1;
            residual_f_corrected = residual_f_wide - {14'd0, s2_count};
        end
        if (s2_count == 0) begin
            q_t_corrected = '0;
            q_f_corrected = '0;
            residual_t_corrected = '0;
            residual_f_corrected = '0;
        end else if (s2_count == 1) begin
            q_t_corrected = s2_x_t;
            q_f_corrected = s2_x_f;
            residual_t_corrected = '0;
            residual_f_corrected = '0;
        end
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            s1_valid <= 1'b0;
            s1_x_t <= '0;
            s1_x_f <= '0;
            s1_recip_t <= '0;
            s1_recip_f <= '0;
            s1_count <= '0;
            s1_tag <= '0;
            s2_valid <= 1'b0;
            s2_product_t <= '0;
            s2_product_f <= '0;
            s2_x_t <= '0;
            s2_x_f <= '0;
            s2_count <= '0;
            s2_tag <= '0;
            out_valid <= 1'b0;
            out_mean_t <= '0;
            out_mean_f <= '0;
            out_quotient_t <= '0;
            out_quotient_f <= '0;
            out_remainder_t <= '0;
            out_remainder_f <= '0;
            out_tag <= '0;
        end else begin
            s1_valid <= in_valid;
            s2_valid <= s1_valid;
            out_valid <= s2_valid;
            if (in_valid) begin
                s1_x_t <= in_sum_t + {20'd0, in_count[4:1]};
                s1_x_f <= in_sum_f + {9'd0, in_count[4:1]};
                s1_recip_t <= reciprocal_t(in_count);
                s1_recip_f <= reciprocal_f(in_count);
                s1_count <= in_count;
                s1_tag <= in_tag;
            end
            if (s1_valid) begin
                if (s1_count > 1) begin
                    s2_product_t <= multiply_25x25(s1_x_t, s1_recip_t);
                    s2_product_f <= multiply_14x14(s1_x_f, s1_recip_f);
                end else begin
                    s2_product_t <= '0;
                    s2_product_f <= '0;
                end
                s2_x_t <= s1_x_t;
                s2_x_f <= s1_x_f;
                s2_count <= s1_count;
                s2_tag <= s1_tag;
            end
            if (s2_valid) begin
                out_quotient_t <= q_t_corrected;
                out_quotient_f <= q_f_corrected;
                out_mean_t <= q_t_corrected[19:0];
                out_mean_f <= q_f_corrected[9:0];
                out_remainder_t <= residual_t_corrected[4:0];
                out_remainder_f <= residual_f_corrected[4:0];
                out_tag <= s2_tag;
            end
        end
    end

    // synthesis translate_off
    always_ff @(posedge clk) begin
        if (!reset && in_valid) begin
            if (in_count > 5'd21)
                $fatal(1, "mean reciprocal count exceeds 21");
            if ((in_count == 0) && ((in_sum_t != 0) || (in_sum_f != 0)))
                $fatal(1, "zero-neighbor sums must be zero");
            if (in_count != 0) begin
                if (in_sum_t > (25'(in_count) * 25'd1000000))
                    $fatal(1, "timestamp sum outside supported domain");
                if (in_sum_f > (14'(in_count) * 14'd699))
                    $fatal(1, "channel sum outside supported domain");
            end
        end
    end
    // synthesis translate_on
endmodule
