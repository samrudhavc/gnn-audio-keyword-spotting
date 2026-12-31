`timescale 1ns/1ps
import graph_pkg::*;

// Isolated timing experiment. Keeps the verified BRAM and numerical
// representation, but registers position preparation, grouped accumulation,
// requantization, and ordered max retirement. One output channel is in flight
// at a time in this first implementation; II=1 is not claimed.
module convolution_tiny_int8_bram_pipelined #(
    parameter int INPUT_FEATURES = 8,
    parameter int OUTPUT_FEATURES = 16,
    parameter int INPUT_ZERO = 123,
    parameter int WEIGHT_ZERO = 131,
    parameter int OUTPUT_ZERO = 147,
    parameter longint INPUT_SCALE_Q32 = 261778656,
    parameter longint MULTIPLIER_Q32 = 62865412,
    parameter int CONTEXT_DEPTH = NUM_CHANNEL,
    parameter string WEIGHTS_PATH = "conv_2_weights.mem"
) (
    input logic clk, reset,
    input event_type in_event,
    input edge_type [MAX_EDGES-1:0] in_edges,
    input logic [7:0] in_features [0:INPUT_FEATURES-1],
    output logic ready, busy,
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [7:0] out_features [0:OUTPUT_FEATURES-1]
);
    localparam int STRIDE = INPUT_FEATURES/8 + 1;
    localparam int TOTAL_TERMS = INPUT_FEATURES + 2;
    localparam int GROUP_SIZE = (TOTAL_TERMS + 3)/4;
    localparam int CONTEXT_ADDR_WIDTH = $clog2(CONTEXT_DEPTH);
    localparam int CONTEXT_WORD_WIDTH = INPUT_FEATURES*8;

    typedef enum logic [2:0] {
        IDLE, SELECT_EDGE, POSITION_PREP, CHANNEL_PIPE, FINISH
    } state_t;
    state_t state;

    event_type event_reg;
    edge_type [MAX_EDGES-1:0] edges_reg;
    logic [7:0] current [0:INPUT_FEATURES-1];
    logic [CONTEXT_WORD_WIDTH-1:0] current_word;
    logic [CONTEXT_WORD_WIDTH-1:0] message_word;
    logic [7:0] position_time_reg, position_channel_reg;
    logic [63:0] weight_words [0:OUTPUT_FEATURES*STRIDE-1];
    logic [7:0] maxima [0:OUTPUT_FEATURES-1];
    logic [4:0] slot;
    integer channel_index;
    integer offset, address;
    logic active_message;

    logic context_address_valid, context_read_enable;
    logic [CONTEXT_ADDR_WIDTH-1:0] context_read_address;
    logic [CONTEXT_WORD_WIDTH-1:0] context_read_data;
    logic context_read_valid;
    logic context_write_enable, context_clear_valid;

    logic signed [39:0] partial_sum_next [0:3];
    logic signed [39:0] partial_sum_reg [0:3];
    logic signed [39:0] accumulator_reg;
    logic signed [71:0] product_next, quotient_next, shifted_next;
    logic [31:0] remainder_next;
    logic [7:0] message_result_next, message_result_reg;

    logic s1_valid, s2_valid, s3_valid;
    logic [4:0] s1_slot, s2_slot, s3_slot;
    logic [6:0] s1_channel, s2_channel, s3_channel;
    logic s1_is_last, s2_is_last, s3_is_last;
    logic issue_done;
    integer group_index;
    logic [63:0] last_word, weight_word;
    logic [7:0] raw_weight, raw_feature;

    initial $readmemh(WEIGHTS_PATH, weight_words);
    assign ready = !reset && state == IDLE;
    assign busy = !ready;

    tiny_context_memory_bram_param #(
        .DEPTH(CONTEXT_DEPTH),
        .DATA_WIDTH(CONTEXT_WORD_WIDTH),
        .ADDR_WIDTH(CONTEXT_ADDR_WIDTH)
    ) context_mem (
        .clk(clk), .reset(reset), .clear_valid(context_clear_valid),
        .write_enable(context_write_enable),
        .write_address(event_reg.f[CONTEXT_ADDR_WIDTH-1:0]),
        .write_data(current_word),
        .read_enable(context_read_enable), .read_address(context_read_address),
        .address_valid(context_address_valid), .read_data(context_read_data),
        .read_valid(context_read_valid)
    );

    always_comb begin
        offset = slot <= F_RADIUS ? int'(slot)*SKIP_STEP :
                 (int'(slot)-MAX_EDGES)*SKIP_STEP;
        address = int'(event_reg.f) + offset;
        context_read_address = (address >= 0 && address < CONTEXT_DEPTH) ?
                               CONTEXT_ADDR_WIDTH'(address) : '0;
        context_read_enable = 1'b0;
        active_message = 1'b0;
        if (slot == MAX_EDGES) begin
            active_message = 1'b1;
        end else if (address >= 0 && address < CONTEXT_DEPTH &&
                     edges_reg[slot].is_connected && context_address_valid) begin
            active_message = 1'b1;
            context_read_enable = (state == SELECT_EDGE);
        end
        context_write_enable = (state == FINISH) && !event_reg.is_last &&
                               (event_reg.f < CONTEXT_DEPTH);
        context_clear_valid = (state == FINISH) && event_reg.is_last;
    end

    function automatic [7:0] quant_position(input integer numerator,
                                             input integer denominator);
        logic [63:0] divisor, dividend, q, r;
        begin
            divisor = 64'(denominator)*INPUT_SCALE_Q32;
            dividend = 64'(numerator)*64'd4294967296 +
                       64'(INPUT_ZERO)*divisor;
            q = dividend/divisor;
            r = dividend%divisor;
            if ((r*2 > divisor) || ((r*2 == divisor) && q[0])) q = q+1;
            quant_position = q > 255 ? 8'hff : q[7:0];
        end
    endfunction

    // Four fixed groups; bias is seeded into group zero. Each add remains
    // signed 40-bit, so regrouping preserves modulo-2^40 addition semantics.
    always_comb begin
        for (int g=0; g<4; g++) partial_sum_next[g] = '0;
        last_word = weight_words[channel_index*STRIDE+STRIDE-1];
        partial_sum_next[0] = {{8{last_word[31]}}, last_word[31:0]};
        weight_word = '0;
        raw_weight = '0;
        raw_feature = '0;
        group_index = 0;
        for (int i=0; i<TOTAL_TERMS; i++) begin
            group_index = i/GROUP_SIZE;
            if (i < INPUT_FEATURES) begin
                weight_word = weight_words[channel_index*STRIDE+i/8];
                raw_weight = weight_word[(i%8)*8 +: 8];
                raw_feature = message_word[8*i +: 8];
            end else if (i == INPUT_FEATURES) begin
                raw_weight = last_word[55:48];
                raw_feature = position_time_reg;
            end else begin
                raw_weight = last_word[63:56];
                raw_feature = position_channel_reg;
            end
            partial_sum_next[group_index] = partial_sum_next[group_index] +
                (int'(raw_feature)-INPUT_ZERO)*(int'(raw_weight)-WEIGHT_ZERO);
        end
    end

    always_comb begin
        product_next = accumulator_reg * $signed(MULTIPLIER_Q32);
        quotient_next = product_next >>> 32;
        remainder_next = product_next[31:0];
        if ((remainder_next > 32'h80000000) ||
            ((remainder_next == 32'h80000000) && quotient_next[0]))
            quotient_next = quotient_next + 1;
        shifted_next = quotient_next + OUTPUT_ZERO;
        if (shifted_next < 0) message_result_next = 0;
        else if (shifted_next > 255) message_result_next = 255;
        else message_result_next = shifted_next[7:0];
    end

    always_comb begin
        current_word = '0;
        for (int i=0; i<INPUT_FEATURES; i++)
            current_word[8*i +: 8] = current[i];
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            event_reg <= '0;
            edges_reg <= '0;
            out_event <= '0;
            out_edges <= '0;
            slot <= '0;
            channel_index <= 0;
            message_word <= '0;
            position_time_reg <= '0;
            position_channel_reg <= '0;
            accumulator_reg <= '0;
            message_result_reg <= '0;
            s1_valid <= 1'b0;
            s2_valid <= 1'b0;
            s3_valid <= 1'b0;
            issue_done <= 1'b0;
            s1_slot <= '0; s2_slot <= '0; s3_slot <= '0;
            s1_channel <= '0; s2_channel <= '0; s3_channel <= '0;
            s1_is_last <= 1'b0; s2_is_last <= 1'b0; s3_is_last <= 1'b0;
            for (int i=0; i<INPUT_FEATURES; i++) current[i] <= '0;
            for (int g=0; g<4; g++) partial_sum_reg[g] <= '0;
            for (int c=0; c<OUTPUT_FEATURES; c++) begin
                maxima[c] <= OUTPUT_ZERO;
                out_features[c] <= '0;
            end
        end else begin
            out_event.valid <= 1'b0;
            case (state)
                IDLE: if (in_event.valid) begin
                    event_reg <= in_event;
                    edges_reg <= in_edges;
                    slot <= '0;
                    channel_index <= 0;
                    for (int i=0; i<INPUT_FEATURES; i++)
                        current[i] <= in_features[i];
                    for (int c=0; c<OUTPUT_FEATURES; c++)
                        maxima[c] <= OUTPUT_ZERO;
                    s1_valid <= 1'b0;
                    s2_valid <= 1'b0;
                    s3_valid <= 1'b0;
                    state <= SELECT_EDGE;
                end
                SELECT_EDGE: begin
                    if (active_message) begin
                        channel_index <= 0;
                        issue_done <= 1'b0;
                        state <= POSITION_PREP;
                    end
                    else if (slot == MAX_EDGES) state <= FINISH;
                    else slot <= slot + 1'b1;
                end
                POSITION_PREP: begin
                    if (slot == MAX_EDGES) begin
                        message_word <= current_word;
                        position_time_reg <= quant_position(0, 20000);
                        position_channel_reg <= quant_position(100, 200);
                        state <= CHANNEL_PIPE;
                    end else if (context_read_valid) begin
                        message_word <= context_read_data;
                        position_time_reg <= quant_position(int'(edges_reg[slot].dt), 20000);
                        position_channel_reg <= quant_position(offset+100, 200);
                        state <= CHANNEL_PIPE;
                    end else begin
                        // Defensive stale/invalid read handling: never consume
                        // an unqualified registered BRAM payload.
                        slot <= slot + 1'b1;
                        state <= SELECT_EDGE;
                    end
                end
                CHANNEL_PIPE: begin
                    // Retire the old stage-3 token before shifting younger
                    // tokens. Channels are issued at II=1 while this edge's
                    // message is stable. The next edge is not read until the
                    // final channel token retires, preserving max ordering.
                    if (s3_valid) begin
                        // synthesis translate_off
                        if (s3_slot != slot || s3_is_last != event_reg.is_last)
                            $error("pipelined INT8 metadata/tag mismatch");
                        // synthesis translate_on
                        if (message_result_reg > maxima[s3_channel])
                            maxima[s3_channel] <= message_result_reg;
                    end

                    s3_valid <= s2_valid;
                    if (s2_valid) begin
                        message_result_reg <= message_result_next;
                        s3_slot <= s2_slot;
                        s3_channel <= s2_channel;
                        s3_is_last <= s2_is_last;
                    end

                    s2_valid <= s1_valid;
                    if (s1_valid) begin
                        accumulator_reg <= partial_sum_reg[0] + partial_sum_reg[1] +
                                           partial_sum_reg[2] + partial_sum_reg[3];
                        s2_slot <= s1_slot;
                        s2_channel <= s1_channel;
                        s2_is_last <= s1_is_last;
                    end

                    if (!issue_done) begin
                        for (int g=0; g<4; g++)
                            partial_sum_reg[g] <= partial_sum_next[g];
                        s1_valid <= 1'b1;
                        s1_slot <= slot;
                        s1_channel <= 7'(channel_index);
                        s1_is_last <= event_reg.is_last;
                        if (channel_index == OUTPUT_FEATURES-1)
                            issue_done <= 1'b1;
                        else
                            channel_index <= channel_index + 1;
                    end else s1_valid <= 1'b0;

                    if (s3_valid && s3_channel == OUTPUT_FEATURES-1) begin
                        // The final token has retired; all younger stages are
                        // empty by in-order issue. Advance only now.
                        s1_valid <= 1'b0;
                        s2_valid <= 1'b0;
                        s3_valid <= 1'b0;
                        issue_done <= 1'b0;
                        if (s3_slot == MAX_EDGES) state <= FINISH;
                        else begin slot <= s3_slot + 1'b1; state <= SELECT_EDGE; end
                    end
                end
                FINISH: begin
                    out_event <= event_reg;
                    out_edges <= edges_reg;
                    for (int c=0; c<OUTPUT_FEATURES; c++)
                        out_features[c] <= maxima[c];
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
