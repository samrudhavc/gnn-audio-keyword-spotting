`timescale 1ns/1ps

// Exact eight-quotient-bit restoring divider. The input contract is
// numerator <= 255*denominator and denominator != 0. One quotient bit is
// decided per registered stage, so tokens can be accepted at II=1.
module tiny_bounded_divider_pipelined #(
    parameter int SUM_WIDTH = 22,
    parameter int COUNT_WIDTH = 15,
    parameter int CHANNELS = 64,
    parameter int CHANNEL_WIDTH = (CHANNELS > 1) ? $clog2(CHANNELS) : 1
) (
    input  logic clk,
    input  logic reset,
    input  logic in_valid,
    input  logic [SUM_WIDTH-1:0] in_numerator,
    input  logic [COUNT_WIDTH-1:0] in_denominator,
    input  logic [CHANNEL_WIDTH-1:0] in_channel,
    output logic out_valid,
    output logic [7:0] out_quotient,
    output logic [COUNT_WIDTH-1:0] out_remainder,
    output logic [COUNT_WIDTH-1:0] out_denominator,
    output logic [CHANNEL_WIDTH-1:0] out_channel
);
    localparam int DIV_WIDTH = (SUM_WIDTH > (COUNT_WIDTH + 7))
                             ? SUM_WIDTH : (COUNT_WIDTH + 7);

    logic valid_pipe [0:8];
    logic [DIV_WIDTH-1:0] remainder_pipe [0:8];
    logic [7:0] quotient_pipe [0:8];
    logic [COUNT_WIDTH-1:0] denominator_pipe [0:8];
    logic [CHANNEL_WIDTH-1:0] channel_pipe [0:8];

    always_ff @(posedge clk) begin
        if (reset) begin
            valid_pipe[0] <= 1'b0;
            remainder_pipe[0] <= '0;
            quotient_pipe[0] <= '0;
            denominator_pipe[0] <= '0;
            channel_pipe[0] <= '0;
        end else begin
            valid_pipe[0] <= in_valid;
            if (in_valid) begin
                remainder_pipe[0] <= {{(DIV_WIDTH-SUM_WIDTH){1'b0}}, in_numerator};
                quotient_pipe[0] <= 8'h00;
                denominator_pipe[0] <= in_denominator;
                channel_pipe[0] <= in_channel;
            end
        end
    end

    for (genvar stage = 1; stage <= 8; stage++) begin : g_quotient_bit
        localparam int QUOTIENT_BIT = 8 - stage;
        localparam logic [7:0] QUOTIENT_MASK = 8'h80 >> (stage - 1);
        logic [DIV_WIDTH-1:0] denominator_extended;
        logic [DIV_WIDTH-1:0] shifted_denominator;
        logic take_bit;
        logic [DIV_WIDTH-1:0] next_remainder;
        logic [7:0] next_quotient;

        assign denominator_extended =
            {{(DIV_WIDTH-COUNT_WIDTH){1'b0}}, denominator_pipe[stage-1]};
        // The widened left operand preserves bits produced by N << QUOTIENT_BIT.
        assign shifted_denominator = denominator_extended << QUOTIENT_BIT;
        assign take_bit = remainder_pipe[stage-1] >= shifted_denominator;
        assign next_remainder = take_bit
                              ? remainder_pipe[stage-1] - shifted_denominator
                              : remainder_pipe[stage-1];
        assign next_quotient = quotient_pipe[stage-1]
                             | (take_bit ? QUOTIENT_MASK : 8'h00);

        always_ff @(posedge clk) begin
            if (reset) begin
                valid_pipe[stage] <= 1'b0;
                remainder_pipe[stage] <= '0;
                quotient_pipe[stage] <= '0;
                denominator_pipe[stage] <= '0;
                channel_pipe[stage] <= '0;
            end else begin
                valid_pipe[stage] <= valid_pipe[stage-1];
                if (valid_pipe[stage-1]) begin
                    remainder_pipe[stage] <= next_remainder;
                    quotient_pipe[stage] <= next_quotient;
                    denominator_pipe[stage] <= denominator_pipe[stage-1];
                    channel_pipe[stage] <= channel_pipe[stage-1];
                end
            end
        end
    end

    assign out_valid = valid_pipe[8] && !reset;
    assign out_quotient = quotient_pipe[8];
    assign out_remainder = remainder_pipe[8][COUNT_WIDTH-1:0];
    assign out_denominator = denominator_pipe[8];
    assign out_channel = channel_pipe[8];

`ifndef SYNTHESIS
    initial begin
        if (SUM_WIDTH < 1 || COUNT_WIDTH < 1 || CHANNELS < 1 ||
            CHANNEL_WIDTH < ((CHANNELS > 1) ? $clog2(CHANNELS) : 1))
            $fatal(1, "unsupported tiny_bounded_divider_pipelined parameters");
    end
    always_ff @(posedge clk) begin
        if (!reset && in_valid && in_denominator == '0)
            $fatal(1, "bounded divider denominator must be nonzero");
        if (!reset && in_valid &&
            {{(DIV_WIDTH-SUM_WIDTH){1'b0}}, in_numerator} >
            ({{(DIV_WIDTH-COUNT_WIDTH){1'b0}}, in_denominator} * 255))
            $fatal(1, "bounded divider input exceeds the unsigned-byte mean bound");
    end
`endif
endmodule
