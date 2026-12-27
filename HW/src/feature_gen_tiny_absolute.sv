`timescale 1ns / 1ps

// Historical absolute-global node features (commit 53279b9).
// The edge generator and edge topology are shared with the verified relative
// implementation. This module reconstructs each connected source coordinate
// from the current event, dt, and the existing 21-slot offset mapping.
import graph_pkg::*;

module feature_gen_tiny_absolute (
    input logic clk,
    input logic reset,
    input event_type in_event,
    input edge_type [MAX_EDGES-1:0] in_edges,
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [15:0] t_feature,
    output logic [15:0] f_feature,
    output logic busy
);

    typedef enum logic [2:0] {IDLE, ACCUMULATE, CALCULATE_MEAN,
                              QUANTIZE, SEND_OUTPUT} state_type;
    state_type state;
    event_type event_reg;
    edge_type [MAX_EDGES-1:0] edges_reg;

    logic [4:0] counter;
    logic [4:0] num_edges;
    logic [24:0] sum_t;
    logic [13:0] sum_f;
    logic [19:0] mean_t;
    logic [9:0] mean_f;

    logic signed [10:0] channel_offset;
    logic signed [10:0] neighbour_channel;
    logic [T_WIDTH-1:0] neighbour_time;

    always_comb begin
        if (counter <= F_RADIUS)
            channel_offset = $signed(int'(counter) * SKIP_STEP);
        else
            channel_offset = $signed((int'(counter) - MAX_EDGES) * SKIP_STEP);

        neighbour_channel = $signed({1'b0, event_reg.f}) + channel_offset;
        neighbour_time = event_reg.t - edges_reg[counter].dt;
    end

    assign busy = (state != IDLE);

    // q = round-to-nearest-even(value / denominator * 65535), matching the
    // checkpoint's zero-point-zero 16-bit input scale (Q32 scale 65537).
    // Python float32 preprocessing has a small set of boundary crossings;
    // those are audited separately in the recovery report.
    function automatic logic [15:0] quantize_absolute(
        input logic [19:0] value,
        input logic [19:0] denominator
    );
        logic [63:0] numerator;
        logic [63:0] divisor;
        logic [63:0] quotient;
        logic [63:0] remainder;
        begin
            numerator = 64'(value) * 64'd65535;
            divisor = 64'(denominator);
            quotient = numerator / divisor;
            remainder = numerator % divisor;
            if ((remainder * 2 > divisor) ||
                ((remainder * 2 == divisor) && quotient[0]))
                quotient = quotient + 1'b1;
            quantize_absolute = quotient > 16'hffff
                ? 16'hffff : quotient[15:0];
        end
    endfunction

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            event_reg <= '0;
            edges_reg <= '0;
            out_event <= '0;
            out_edges <= '0;
            counter <= '0;
            num_edges <= '0;
            sum_t <= '0;
            sum_f <= '0;
            mean_t <= '0;
            mean_f <= '0;
            t_feature <= '0;
            f_feature <= '0;
        end else begin
            out_event.valid <= 1'b0;
            case (state)
                IDLE: if (in_event.valid) begin
                    event_reg <= in_event;
                    edges_reg <= in_edges;
                    counter <= '0;
                    num_edges <= '0;
                    sum_t <= '0;
                    sum_f <= '0;
                    state <= ACCUMULATE;
                end

                ACCUMULATE: begin
                    if (edges_reg[counter].is_connected) begin
                        sum_t <= sum_t +
                            {{(25-T_WIDTH){1'b0}}, neighbour_time};
                        sum_f <= sum_f + neighbour_channel[9:0];
                        num_edges <= num_edges + 1'b1;
                    end
                    if (counter == MAX_EDGES-1)
                        state <= CALCULATE_MEAN;
                    else
                        counter <= counter + 1'b1;
                end

                // Positive integer sums use C++ std::round semantics:
                // nearest integer, with exact halves rounded upward.
                CALCULATE_MEAN: begin
                    if (num_edges == 0) begin
                        mean_t <= '0;
                        mean_f <= '0;
                    end else begin
                        mean_t <= (sum_t + (num_edges >> 1)) / num_edges;
                        mean_f <= (sum_f + (num_edges >> 1)) / num_edges;
                    end
                    state <= QUANTIZE;
                end

                QUANTIZE: begin
                    t_feature <= quantize_absolute(mean_t, 20'd1000000);
                    f_feature <= quantize_absolute({10'b0, mean_f}, 20'd700);
                    state <= SEND_OUTPUT;
                end

                SEND_OUTPUT: begin
                    out_event <= event_reg;
                    out_event.valid <= 1'b1;
                    out_edges <= edges_reg;
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

    // synthesis translate_off
    always @(posedge clk) begin
        if (!reset && state == ACCUMULATE && edges_reg[counter].is_connected) begin
            if (edges_reg[counter].dt > event_reg.t)
                $fatal(1, "absolute feature: edge dt exceeds event timestamp");
            if (neighbour_channel < 0 || neighbour_channel >= NUM_CHANNEL)
                $fatal(1, "absolute feature: connected source channel out of range");
        end
        if (!reset && busy && in_event.valid)
            $fatal(1, "feature_gen_tiny_absolute: input while busy");
    end
    // synthesis translate_on
endmodule
