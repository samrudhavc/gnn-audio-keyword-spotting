`timescale 1ns / 1ps
import graph_pkg::*;

// Fixed-point Tiny Conv1. Input is accepted when ready && in_event.valid.
// out_event.valid is a one-cycle pulse; the receiver must always accept it.
// Context belongs to a sample and is invalidated after its last event.
module convolution_tiny_conv1 #(
    parameter string WEIGHTS_PATH = "conv_1_weights.mem"
) (
    input logic clk, reset,
    input event_type in_event,
    input edge_type [MAX_EDGES-1:0] in_edges,
    input logic [15:0] t_feature, f_feature,
    output logic ready, busy,
    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,
    output logic [7:0] out_features [0:7]
);
    typedef enum logic [1:0] {IDLE, ISSUE, COLLECT, DONE} state_t;
    state_t state;
    event_type event_reg;
    edge_type [MAX_EDGES-1:0] edges_reg;
    logic [15:0] time_reg, freq_reg;
    logic [15:0] context_time [0:NUM_CHANNEL-1];
    logic [15:0] context_freq [0:NUM_CHANNEL-1];
    logic [NUM_CHANNEL-1:0] context_valid;
    logic [95:0] weights_mem [0:7];
    logic [7:0] maxima [0:7];
    logic [4:0] slot;
    logic signed [16:0] features [3:0];
    logic signed [16:0] weights [7:0][3:0];
    logic signed [31:0] biases [7:0];
    logic [7:0] result [7:0];
    logic [7:0] result_valid;
    logic message_valid;
    integer offset, address;

    initial $readmemh(WEIGHTS_PATH, weights_mem);
    assign ready = state == IDLE;
    assign busy = !ready;

    // round-to-nearest, ties-to-even, including positive saturation.
    function automatic [15:0] quant_position(input integer numerator, input integer denominator);
        logic [63:0] dividend, divisor, q, r;
        begin
            dividend = 64'(numerator) * 64'd4294967296;
            divisor = 64'(denominator) * 64'd65537;
            q = dividend / divisor;
            r = dividend % divisor;
            if ((r * 2 > divisor) || ((r * 2 == divisor) && q[0])) q = q + 1;
            quant_position = q > 65535 ? 16'hffff : q[15:0];
        end
    endfunction

    always_comb begin
        offset = slot <= F_RADIUS ? int'(slot)*SKIP_STEP : (int'(slot)-MAX_EDGES)*SKIP_STEP;
        address = int'(event_reg.f) + offset;
        features[0] = 0; features[1] = 0; features[2] = 0; features[3] = 0;
        message_valid = 0;
        if (slot == MAX_EDGES) begin
            features[0] = $signed({1'b0,time_reg});
            features[1] = $signed({1'b0,freq_reg});
            features[3] = $signed({1'b0,quant_position(100,200)});
            message_valid = 1;
        end else if (address >= 0 && address < NUM_CHANNEL) begin
            if (edges_reg[slot].is_connected && context_valid[address]) begin
                features[0] = $signed({1'b0,context_time[address]});
                features[1] = $signed({1'b0,context_freq[address]});
                features[2] = $signed({1'b0,quant_position(int'(edges_reg[slot].dt),20000)});
                features[3] = $signed({1'b0,quant_position(offset+100,200)});
                message_valid = 1;
            end
        end
        for (int c=0; c<8; c++) begin
            biases[c] = $signed(weights_mem[c][31:0]);
            for (int j=0; j<4; j++)
                weights[c][j] = $signed({1'b0,weights_mem[c][32+16*j +: 16]}) - 17'sd27166;
        end
    end

    for (genvar c=0; c<8; c++) begin : macs
        vector_multiplication_tiny mac (
            .clk(clk), .reset(reset), .in_valid(state == ISSUE && message_valid),
            .feature_matrix(features), .weight_matrix(weights[c]), .bias(biases[c]),
            .output_matrix(result[c]), .out_valid(result_valid[c])
        );
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE; context_valid <= '0; out_event <= '0; out_edges <= '0;
            event_reg <= '0; edges_reg <= '0; slot <= 0; time_reg <= 0; freq_reg <= 0;
            for (int c=0; c<8; c++) begin maxima[c] <= 123; out_features[c] <= 0; end
        end else begin
            out_event.valid <= 0;
            case (state)
                IDLE: if (in_event.valid) begin
                    event_reg <= in_event; edges_reg <= in_edges;
                    time_reg <= t_feature; freq_reg <= f_feature; slot <= 0;
                    for (int c=0; c<8; c++) maxima[c] <= 123;
                    state <= ISSUE;
                end
                ISSUE: state <= COLLECT;
                COLLECT: begin
                    if (result_valid[0])
                        for (int c=0; c<8; c++)
                            if (result[c] > maxima[c]) maxima[c] <= result[c];
                    if (slot == MAX_EDGES) state <= DONE;
                    else begin slot <= slot + 1; state <= ISSUE; end
                end
                DONE: begin
                    out_event <= event_reg; out_edges <= edges_reg;
                    for (int c=0; c<8; c++) out_features[c] <= maxima[c];
                    if (event_reg.is_last) context_valid <= '0;
                    else if (event_reg.f < NUM_CHANNEL) begin
                        context_time[event_reg.f] <= time_reg;
                        context_freq[event_reg.f] <= freq_reg;
                        context_valid[event_reg.f] <= 1;
                    end
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
