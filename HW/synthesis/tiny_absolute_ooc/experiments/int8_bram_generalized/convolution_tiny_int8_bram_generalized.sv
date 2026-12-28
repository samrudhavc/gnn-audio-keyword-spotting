`timescale 1ns / 1ps
import graph_pkg::*;

// Isolated parameterized BRAM-context version of the verified shared INT8
// convolution engine. Arithmetic, message order and FSM match the golden
// engine. Payload bytes use the original low-byte-first channel ordering.
module convolution_tiny_int8_bram_generalized #(
    parameter int INPUT_FEATURES = 8,
    parameter int OUTPUT_FEATURES = 16,
    parameter int INPUT_ZERO = 123,
    parameter int WEIGHT_ZERO = 131,
    parameter int OUTPUT_ZERO = 147,
    parameter longint INPUT_SCALE_Q32 = 261778656,
    parameter longint MULTIPLIER_Q32 = 62865412,
    parameter int CONTEXT_DEPTH = NUM_CHANNEL,
    parameter string WEIGHTS_PATH = "conv_2_weights.mem"
)(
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
    localparam int CONTEXT_ADDR_WIDTH = $clog2(CONTEXT_DEPTH);
    localparam int CONTEXT_WORD_WIDTH = INPUT_FEATURES*8;
    typedef enum logic [1:0] {IDLE, SELECT_EDGE, CALCULATE, FINISH} state_t;

    state_t state;
    event_type event_reg;
    edge_type [MAX_EDGES-1:0] edges_reg;
    logic [7:0] current [0:INPUT_FEATURES-1];
    logic [CONTEXT_WORD_WIDTH-1:0] current_word;
    logic [CONTEXT_WORD_WIDTH-1:0] context_read_data;
    logic [63:0] weight_words [0:OUTPUT_FEATURES*STRIDE-1];
    logic [7:0] maxima [0:OUTPUT_FEATURES-1];
    logic [4:0] slot;
    integer channel_index;
    integer offset, address;
    logic active_message;
    logic [7:0] position_time, position_channel;
    logic signed [39:0] accumulator;
    logic signed [71:0] product, quotient, shifted;
    logic [31:0] remainder;
    logic [7:0] message_result;
    logic [63:0] last_word, weight_word;
    logic [7:0] raw_weight, raw_feature;
    logic context_address_valid;
    logic context_read_enable;
    logic [CONTEXT_ADDR_WIDTH-1:0] context_read_address;
    logic context_read_valid;
    logic context_write_enable, context_clear_valid;

    initial $readmemh(WEIGHTS_PATH, weight_words);
    assign ready = !reset && state == IDLE;
    assign busy = !ready;

    tiny_context_memory_bram_param #(
        .DEPTH(CONTEXT_DEPTH), .DATA_WIDTH(CONTEXT_WORD_WIDTH),
        .ADDR_WIDTH(CONTEXT_ADDR_WIDTH)
    ) context_mem (
        .clk(clk), .reset(reset), .clear_valid(context_clear_valid),
        .write_enable(context_write_enable), .write_address(event_reg.f[CONTEXT_ADDR_WIDTH-1:0]),
        .write_data(current_word), .read_enable(context_read_enable),
        .read_address(context_read_address), .address_valid(context_address_valid),
        .read_data(context_read_data), .read_valid(context_read_valid)
    );

    always_comb begin
        offset = slot <= F_RADIUS ? int'(slot)*SKIP_STEP : (int'(slot)-MAX_EDGES)*SKIP_STEP;
        address = int'(event_reg.f) + offset;
        context_read_address = (address >= 0 && address < CONTEXT_DEPTH) ? CONTEXT_ADDR_WIDTH'(address) : '0;
        context_read_enable = 1'b0;
        active_message = 1'b0;
        position_time = quant_position(0, 20000);
        position_channel = quant_position(100, 200);
        if (slot == MAX_EDGES) active_message = 1'b1;
        else if (address >= 0 && address < CONTEXT_DEPTH && edges_reg[slot].is_connected) begin
            context_read_enable = (state == SELECT_EDGE);
            if (context_address_valid) begin
                active_message = 1'b1;
                position_time = quant_position(int'(edges_reg[slot].dt), 20000);
                position_channel = quant_position(offset+100, 200);
            end
        end

        context_write_enable = (state == FINISH) && !event_reg.is_last && (event_reg.f < CONTEXT_DEPTH);
        context_clear_valid = (state == FINISH) && event_reg.is_last;

        last_word = weight_words[channel_index*STRIDE+STRIDE-1];
        accumulator = {{8{last_word[31]}}, last_word[31:0]};
        weight_word = '0;
        raw_weight = '0;
        raw_feature = '0;
        for (int i=0; i<INPUT_FEATURES+2; i++) begin
            if (i < INPUT_FEATURES) begin
                weight_word = weight_words[channel_index*STRIDE+i/8];
                raw_weight = weight_word[(i%8)*8 +: 8];
                if (slot == MAX_EDGES) raw_feature = current[i];
                else if (address >= 0 && address < CONTEXT_DEPTH)
                    raw_feature = context_read_data[8*i +: 8];
                else raw_feature = '0;
            end else if (i == INPUT_FEATURES) begin
                raw_weight = last_word[55:48];
                raw_feature = position_time;
            end else begin
                raw_weight = last_word[63:56];
                raw_feature = position_channel;
            end
            accumulator = accumulator + (int'(raw_feature)-INPUT_ZERO)*(int'(raw_weight)-WEIGHT_ZERO);
        end
        product = accumulator * $signed(MULTIPLIER_Q32);
        quotient = product >>> 32;
        remainder = product[31:0];
        if ((remainder > 32'h80000000) || ((remainder == 32'h80000000) && quotient[0]))
            quotient = quotient + 1;
        shifted = quotient + OUTPUT_ZERO;
        if (shifted < 0) message_result = 0;
        else if (shifted > 255) message_result = 255;
        else message_result = shifted[7:0];
    end

    function automatic [7:0] quant_position(input integer numerator, input integer denominator);
        logic [63:0] divisor, dividend, q, r;
        begin
            divisor = 64'(denominator)*INPUT_SCALE_Q32;
            dividend = 64'(numerator)*64'd4294967296 + 64'(INPUT_ZERO)*divisor;
            q = dividend/divisor;
            r = dividend%divisor;
            if ((r*2 > divisor) || ((r*2 == divisor) && q[0])) q = q+1;
            quant_position = q > 255 ? 8'hff : q[7:0];
        end
    endfunction

    always_comb begin
        current_word = '0;
        for (int i=0; i<INPUT_FEATURES; i++) current_word[8*i +: 8] = current[i];
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE; event_reg <= '0; edges_reg <= '0; out_event <= '0; out_edges <= '0;
            slot <= 0; channel_index <= 0;
            for (int i=0; i<INPUT_FEATURES; i++) current[i] <= 0;
            for (int c=0; c<OUTPUT_FEATURES; c++) begin maxima[c] <= OUTPUT_ZERO; out_features[c] <= 0; end
        end else begin
            out_event.valid <= 0;
            case (state)
                IDLE: if (in_event.valid) begin
                    event_reg <= in_event; edges_reg <= in_edges; slot <= 0; channel_index <= 0;
                    for (int i=0; i<INPUT_FEATURES; i++) current[i] <= in_features[i];
                    for (int c=0; c<OUTPUT_FEATURES; c++) maxima[c] <= OUTPUT_ZERO;
                    state <= SELECT_EDGE;
                end
                SELECT_EDGE: begin
                    if (active_message) begin channel_index <= 0; state <= CALCULATE; end
                    else if (slot == MAX_EDGES) state <= FINISH;
                    else slot <= slot+1;
                end
                CALCULATE: begin
                    if (message_result > maxima[channel_index]) maxima[channel_index] <= message_result;
                    if (channel_index == OUTPUT_FEATURES-1) begin
                        if (slot == MAX_EDGES) state <= FINISH;
                        else begin slot <= slot+1; state <= SELECT_EDGE; end
                    end else channel_index <= channel_index+1;
                end
                FINISH: begin
                    out_event <= event_reg; out_edges <= edges_reg;
                    for (int c=0; c<OUTPUT_FEATURES; c++) out_features[c] <= maxima[c];
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
