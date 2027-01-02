`timescale 1ns/1ps

// Isolated pipelined replacement for the Tiny 64-channel unsigned-byte mean
// pool. Interface, input accumulation, overflow, reset, and output hold
// semantics match tiny_mean_pool. One channel is issued each cycle after the
// final event; the divider has eight registered quotient-bit stages, followed
// by nearest-even rounding into the indexed output byte register.
module tiny_mean_pool_pipelined #(
    parameter int CHANNELS = 64,
    parameter int MAX_EVENTS = 16384,
    parameter int COUNT_WIDTH = $clog2(MAX_EVENTS + 1),
    parameter int SUM_WIDTH = $clog2(MAX_EVENTS * 255 + 1),
    parameter int CHANNEL_WIDTH = (CHANNELS > 1) ? $clog2(CHANNELS) : 1
) (
    input logic clk,
    input logic reset,
    input logic in_valid,
    input logic in_last,
    input logic [7:0] in_features [0:CHANNELS-1],
    output logic in_ready,
    output logic out_valid,
    input logic out_ready,
    output logic out_error,
    output logic [7:0] out_features [0:CHANNELS-1]
);
    typedef enum logic [1:0] {ACCUMULATE, ISSUE, DRAIN, HOLD} state_t;
    state_t state;

    logic [SUM_WIDTH-1:0] sums [0:CHANNELS-1];
    logic [COUNT_WIDTH-1:0] count;
    logic overflow;
    logic [CHANNEL_WIDTH-1:0] issue_channel;
    logic sum_overflow;
    logic [SUM_WIDTH:0] sum_extended;

    logic divider_in_valid;
    logic [7:0] divider_quotient;
    logic [COUNT_WIDTH-1:0] divider_remainder;
    logic [COUNT_WIDTH-1:0] divider_denominator;
    logic [CHANNEL_WIDTH-1:0] divider_channel;
    logic divider_out_valid;

    logic [COUNT_WIDTH:0] doubled_remainder;
    logic [COUNT_WIDTH:0] denominator_extended;
    logic [8:0] rounded_quotient;
    logic [7:0] rounded_byte;

    assign in_ready = !reset && state == ACCUMULATE;
    assign out_valid = !reset && state == HOLD;
    assign divider_in_valid = !reset && state == ISSUE;

    always_comb begin
        sum_overflow = 1'b0;
        sum_extended = '0;
        for (int i = 0; i < CHANNELS; i++) begin
            sum_extended = {1'b0, sums[i]} + {{(SUM_WIDTH-7){1'b0}}, in_features[i]};
            if (sum_extended[SUM_WIDTH]) sum_overflow = 1'b1;
        end
    end

    tiny_bounded_divider_pipelined #(
        .SUM_WIDTH(SUM_WIDTH),
        .COUNT_WIDTH(COUNT_WIDTH),
        .CHANNELS(CHANNELS),
        .CHANNEL_WIDTH(CHANNEL_WIDTH)
    ) divider (
        .clk(clk), .reset(reset),
        .in_valid(divider_in_valid),
        .in_numerator(sums[issue_channel]),
        .in_denominator(count),
        .in_channel(issue_channel),
        .out_valid(divider_out_valid),
        .out_quotient(divider_quotient),
        .out_remainder(divider_remainder),
        .out_denominator(divider_denominator),
        .out_channel(divider_channel)
    );

    always_comb begin
        doubled_remainder = {1'b0, divider_remainder} << 1;
        denominator_extended = {1'b0, divider_denominator};
        rounded_quotient = {1'b0, divider_quotient};
        if (doubled_remainder > denominator_extended ||
            (doubled_remainder == denominator_extended && divider_quotient[0]))
            rounded_quotient = rounded_quotient + 9'd1;
        rounded_byte = (rounded_quotient > 9'd255) ? 8'hff : rounded_quotient[7:0];
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= ACCUMULATE;
            count <= '0;
            overflow <= 1'b0;
            issue_channel <= '0;
            out_error <= 1'b0;
            for (int i = 0; i < CHANNELS; i++) begin
                sums[i] <= '0;
                out_features[i] <= '0;
            end
        end else begin
            case (state)
                ACCUMULATE: begin
                    if (in_valid && in_ready) begin
                        if (count >= MAX_EVENTS || sum_overflow || overflow) begin
                            overflow <= 1'b1;
                            if (in_last) begin
                                out_error <= 1'b1;
                                for (int i = 0; i < CHANNELS; i++) out_features[i] <= 8'h00;
                                state <= HOLD;
                            end
                        end else begin
                            count <= count + 1'b1;
                            for (int i = 0; i < CHANNELS; i++)
                                sums[i] <= sums[i] + in_features[i];
                            if (in_last) begin
                                issue_channel <= '0;
                                state <= ISSUE;
                            end
                        end
                    end
                end

                ISSUE: begin
                    // The divider captures the selected sum and channel tag on
                    // this edge. The held count is the transaction denominator.
                    // Retirement overlaps issuance once the first tokens reach
                    // stage 8; ignoring these outputs would lose early channels.
                    if (divider_out_valid)
                        out_features[divider_channel] <= rounded_byte;
                    if (divider_in_valid) begin
                        if (issue_channel == CHANNELS-1) state <= DRAIN;
                        else issue_channel <= issue_channel + 1'b1;
                    end
                end

                DRAIN: begin
                    if (divider_out_valid) begin
                        out_features[divider_channel] <= rounded_byte;
                        if (divider_channel == CHANNELS-1) begin
                            out_error <= 1'b0;
                            state <= HOLD;
                        end
                    end
                end

                HOLD: begin
                    if (out_ready) begin
                        state <= ACCUMULATE;
                        count <= '0;
                        overflow <= 1'b0;
                        out_error <= 1'b0;
                        for (int i = 0; i < CHANNELS; i++) sums[i] <= '0;
                    end
                end

                default: state <= ACCUMULATE;
            endcase
        end
    end

`ifndef SYNTHESIS
    initial begin
        if (CHANNELS < 1 || MAX_EVENTS < 1 ||
            COUNT_WIDTH < $clog2(MAX_EVENTS + 1) || SUM_WIDTH < 8 ||
            CHANNEL_WIDTH < ((CHANNELS > 1) ? $clog2(CHANNELS) : 1))
            $fatal(1, "unsupported tiny_mean_pool_pipelined parameter configuration");
    end
    always @(posedge clk) begin
        if (!reset && state == DRAIN && divider_out_valid && divider_channel >= CHANNELS)
            $fatal(1, "bounded divider returned an out-of-range channel tag");
    end
`endif
endmodule
