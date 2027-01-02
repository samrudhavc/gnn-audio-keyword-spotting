`timescale 1ns / 1ps
import graph_pkg::*;

// Isolated pipelined arithmetic variant of feature_gen_tiny_absolute.
// Edge traversal and accumulation semantics are preserved. A single feature
// event remains in flight, while its mean and Q16 arithmetic use II=1 pipes.
module feature_gen_tiny_absolute_pipelined (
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
    typedef enum logic [2:0] {
        IDLE, ACCUMULATE, ISSUE_MEAN, WAIT_MEAN, WAIT_NORMALIZE, SEND_OUTPUT
    } state_type;
    state_type state;

    event_type event_reg;
    edge_type [MAX_EDGES-1:0] edges_reg;
    logic [4:0] counter, num_edges;
    logic [24:0] sum_t;
    logic [13:0] sum_f;
    logic signed [10:0] channel_offset;
    logic signed [10:0] neighbour_channel;
    logic [T_WIDTH-1:0] neighbour_time;

    logic [15:0] next_tag, active_tag;
    logic mean_in_valid, mean_out_valid;
    logic [19:0] mean_t;
    logic [9:0] mean_f;
    logic [24:0] mean_q_t;
    logic [13:0] mean_q_f;
    logic [4:0] mean_r_t, mean_r_f;
    logic [15:0] mean_out_tag;
    logic normalize_out_valid;
    logic [15:0] normalize_t, normalize_f, normalize_out_tag;
    logic [16:0] normalize_floor_q_t, normalize_floor_q_f;
    logic [19:0] normalize_r_t;
    logic [9:0] normalize_r_f;

    always_comb begin
        if (counter <= F_RADIUS)
            channel_offset = $signed(int'(counter) * SKIP_STEP);
        else
            channel_offset = $signed((int'(counter) - MAX_EDGES) * SKIP_STEP);
        neighbour_channel = $signed({1'b0, event_reg.f}) + channel_offset;
        neighbour_time = event_reg.t - edges_reg[counter].dt;
        mean_in_valid = (state == ISSUE_MEAN);
    end

    assign busy = (state != IDLE);

    tiny_absolute_mean_reciprocal mean_pipe (
        .clk(clk), .reset(reset), .in_valid(mean_in_valid),
        .in_sum_t(sum_t), .in_sum_f(sum_f), .in_count(num_edges), .in_tag(active_tag),
        .out_valid(mean_out_valid), .out_mean_t(mean_t), .out_mean_f(mean_f),
        .out_quotient_t(mean_q_t), .out_quotient_f(mean_q_f),
        .out_remainder_t(mean_r_t), .out_remainder_f(mean_r_f), .out_tag(mean_out_tag)
    );

    tiny_absolute_q16_normalization normalize_pipe (
        .clk(clk), .reset(reset), .in_valid(mean_out_valid),
        .in_mean_t(mean_t), .in_mean_f(mean_f), .in_tag(mean_out_tag),
        .out_valid(normalize_out_valid), .out_feature_t(normalize_t),
        .out_feature_f(normalize_f), .out_floor_q_t(normalize_floor_q_t),
        .out_floor_q_f(normalize_floor_q_f), .out_remainder_t(normalize_r_t),
        .out_remainder_f(normalize_r_f), .out_tag(normalize_out_tag)
    );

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
            t_feature <= '0;
            f_feature <= '0;
            next_tag <= '0;
            active_tag <= '0;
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
                    active_tag <= next_tag;
                    next_tag <= next_tag + 16'd1;
                    state <= ACCUMULATE;
                end

                ACCUMULATE: begin
                    if (edges_reg[counter].is_connected) begin
                        sum_t <= sum_t + {{(25-T_WIDTH){1'b0}}, neighbour_time};
                        sum_f <= sum_f + neighbour_channel[9:0];
                        num_edges <= num_edges + 5'd1;
                    end
                    if (counter == MAX_EDGES-1) begin
                        state <= ISSUE_MEAN;
                    end else begin
                        counter <= counter + 5'd1;
                    end
                end

                ISSUE_MEAN: state <= WAIT_MEAN;

                WAIT_MEAN: if (mean_out_valid) begin
                    if (mean_out_tag != active_tag)
                        $fatal(1, "pipelined feature mean tag mismatch");
                    state <= WAIT_NORMALIZE;
                end

                WAIT_NORMALIZE: if (normalize_out_valid) begin
                    if (normalize_out_tag != active_tag)
                        $fatal(1, "pipelined feature normalization tag mismatch");
                    t_feature <= normalize_t;
                    f_feature <= normalize_f;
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
                $fatal(1, "pipelined absolute feature: edge dt exceeds event timestamp");
            if (neighbour_channel < 0 || neighbour_channel >= NUM_CHANNEL)
                $fatal(1, "pipelined absolute feature: connected source channel out of range");
        end
        if (!reset && busy && in_event.valid)
            $fatal(1, "feature_gen_tiny_absolute_pipelined: input while busy");
        if (!reset && normalize_out_valid && (state != WAIT_NORMALIZE))
            $fatal(1, "pipelined feature: unowned normalization token");
    end
    // synthesis translate_on
endmodule
