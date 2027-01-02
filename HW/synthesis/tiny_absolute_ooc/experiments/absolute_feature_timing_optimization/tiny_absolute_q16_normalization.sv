`timescale 1ns / 1ps

// Exact Q16 normalization for the two protected Tiny absolute feature means.
// Inputs are the complete representable 20-bit/10-bit words. Three registered
// stages, no backpressure, initiation interval one. Mean rounding is performed
// upstream and is deliberately not combined with this RNE stage.
module tiny_absolute_q16_normalization (
    input  logic        clk,
    input  logic        reset,
    input  logic        in_valid,
    input  logic [19:0] in_mean_t,
    input  logic [9:0]  in_mean_f,
    input  logic [15:0] in_tag,
    output logic        out_valid,
    output logic [15:0] out_feature_t,
    output logic [15:0] out_feature_f,
    output logic [16:0] out_floor_q_t,
    output logic [16:0] out_floor_q_f,
    output logic [19:0] out_remainder_t,
    output logic [9:0]  out_remainder_f,
    output logic [15:0] out_tag
);
    localparam logic [16:0] RECIP_T = 17'd68718;
    localparam logic [16:0] RECIP_F = 17'd95868;

    function automatic logic [36:0] multiply_20x17(
        input logic [19:0] a, input logic [16:0] b
    );
        logic [36:0] ae, be;
        begin
            ae = {17'd0, a};
            be = {20'd0, b};
            multiply_20x17 = ae * be;
        end
    endfunction

    function automatic logic [26:0] multiply_10x17(
        input logic [9:0] a, input logic [16:0] b
    );
        logic [26:0] ae, be;
        begin
            ae = {17'd0, a};
            be = {10'd0, b};
            multiply_10x17 = ae * be;
        end
    endfunction

    function automatic logic [36:0] multiply_q17_by_time_denominator(
        input logic [16:0] q
    );
        logic [36:0] qe;
        begin
            qe = {20'd0, q};
            multiply_q17_by_time_denominator = qe * 37'd1000000;
        end
    endfunction

    function automatic logic [26:0] multiply_q17_by_channel_denominator(
        input logic [16:0] q
    );
        logic [26:0] qe;
        begin
            qe = {10'd0, q};
            multiply_q17_by_channel_denominator = qe * 27'd700;
        end
    endfunction

    logic        s1_valid, s2_valid;
    logic [36:0] s1_recip_product_t;
    logic [26:0] s1_recip_product_f;
    logic [35:0] s1_numerator_t;
    logic [25:0] s1_numerator_f;
    logic [15:0] s1_tag;

    logic [16:0] s2_q0_t, s2_q0_f;
    logic [36:0] s2_numerator_t, s2_qd_t;
    logic [26:0] s2_numerator_f, s2_qd_f;
    logic [15:0] s2_tag;

    logic [36:0] residual_t_raw, residual_t;
    logic [26:0] residual_f_raw, residual_f;
    logic [16:0] floor_q_t, floor_q_f;
    logic [20:0] twice_remainder_t;
    logic [10:0] twice_remainder_f;
    logic [17:0] rounded_q_t, rounded_q_f;

    always_comb begin
        residual_t_raw = s2_numerator_t - s2_qd_t;
        residual_f_raw = s2_numerator_f - s2_qd_f;
        floor_q_t = s2_q0_t;
        floor_q_f = s2_q0_f;
        residual_t = residual_t_raw;
        residual_f = residual_f_raw;
        if (residual_t_raw >= 37'd1000000) begin
            floor_q_t = s2_q0_t + 17'd1;
            residual_t = residual_t_raw - 37'd1000000;
        end
        if (residual_f_raw >= 27'd700) begin
            floor_q_f = s2_q0_f + 17'd1;
            residual_f = residual_f_raw - 27'd700;
        end
        twice_remainder_t = {residual_t[19:0], 1'b0};
        twice_remainder_f = {residual_f[9:0], 1'b0};
        rounded_q_t = {1'b0, floor_q_t} +
            ((twice_remainder_t > 21'd1000000) ||
             ((twice_remainder_t == 21'd1000000) && floor_q_t[0]));
        rounded_q_f = {1'b0, floor_q_f} +
            ((twice_remainder_f > 11'd700) ||
             ((twice_remainder_f == 11'd700) && floor_q_f[0]));
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            s1_valid <= 1'b0;
            s1_recip_product_t <= '0;
            s1_recip_product_f <= '0;
            s1_numerator_t <= '0;
            s1_numerator_f <= '0;
            s1_tag <= '0;
            s2_valid <= 1'b0;
            s2_q0_t <= '0;
            s2_q0_f <= '0;
            s2_numerator_t <= '0;
            s2_numerator_f <= '0;
            s2_qd_t <= '0;
            s2_qd_f <= '0;
            s2_tag <= '0;
            out_valid <= 1'b0;
            out_feature_t <= '0;
            out_feature_f <= '0;
            out_floor_q_t <= '0;
            out_floor_q_f <= '0;
            out_remainder_t <= '0;
            out_remainder_f <= '0;
            out_tag <= '0;
        end else begin
            s1_valid <= in_valid;
            s2_valid <= s1_valid;
            out_valid <= s2_valid;
            if (in_valid) begin
                s1_recip_product_t <= multiply_20x17(in_mean_t, RECIP_T);
                s1_recip_product_f <= multiply_10x17(in_mean_f, RECIP_F);
                s1_numerator_t <= {in_mean_t, 16'd0} - {16'd0, in_mean_t};
                s1_numerator_f <= {in_mean_f, 16'd0} - {16'd0, in_mean_f};
                s1_tag <= in_tag;
            end
            if (s1_valid) begin
                s2_q0_t <= s1_recip_product_t[36:20];
                s2_q0_f <= s1_recip_product_f[26:10];
                s2_numerator_t <= {1'b0, s1_numerator_t};
                s2_numerator_f <= {1'b0, s1_numerator_f};
                s2_qd_t <= multiply_q17_by_time_denominator(s1_recip_product_t[36:20]);
                s2_qd_f <= multiply_q17_by_channel_denominator(s1_recip_product_f[26:10]);
                s2_tag <= s1_tag;
            end
            if (s2_valid) begin
                out_floor_q_t <= floor_q_t;
                out_floor_q_f <= floor_q_f;
                out_remainder_t <= residual_t[19:0];
                out_remainder_f <= residual_f[9:0];
                out_feature_t <= (rounded_q_t > 18'd65535) ? 16'hffff : rounded_q_t[15:0];
                out_feature_f <= (rounded_q_f > 18'd65535) ? 16'hffff : rounded_q_f[15:0];
                out_tag <= s2_tag;
            end
        end
    end
endmodule
