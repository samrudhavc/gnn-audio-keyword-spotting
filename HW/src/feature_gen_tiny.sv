`timescale 1ns / 1ps

import graph_pkg::*;

module feature_gen_tiny (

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
        IDLE,
        ACCUMULATE,
        CALCULATE_MEAN,
        QUANTIZE,
        SEND_OUTPUT
    } state_type;

    state_type state;

    event_type event_reg;

    edge_type [MAX_EDGES-1:0] edges_reg;

    logic [4:0] counter;
    logic [4:0] num_edges;

    logic [18:0] sum_t;
    logic [11:0] sum_f;

    logic [14:0] mean_t;
    logic [6:0] mean_f;

    logic [7:0] channel_distance;

    // ----------------------------------------
    // Absolute channel difference
    // ----------------------------------------

    always_comb begin

        if (counter <= F_RADIUS)

            channel_distance =
                int'(counter) * SKIP_STEP;

        else

            channel_distance =
                (MAX_EDGES - int'(counter))
                * SKIP_STEP;

    end

    assign busy = (state != IDLE);

    // ----------------------------------------
    // Initial integer quantization function
    //
    // Round to nearest, ties to even.
    // ----------------------------------------

    function automatic logic [15:0]
        quantize_feature(

            input logic [31:0] value,
            input logic [31:0] radius

        );

        logic [31:0] numerator;
        logic [31:0] quotient;
        logic [31:0] remainder;

        begin

            numerator = value * 32'd65535;

            quotient = numerator / radius;
            remainder = numerator % radius;

            if (
                (2 * remainder > radius) ||
                (
                    (2 * remainder == radius) &&
                    quotient[0]
                )
            )

                quotient = quotient + 1;

            if (quotient > 65535)

                quantize_feature = 16'hFFFF;

            else

                quantize_feature = quotient[15:0];

        end

    endfunction

    // Automatically generated file.
// Tiny Conv1 input quantization.
// Do not edit manually.

function automatic logic [15:0]
correct_time_feature(
    input logic [14:0] mean_value,
    input logic [15:0] base_value
);
    begin
        case (mean_value)
            15'd3243: correct_time_feature = 16'd10626;
            15'd5458: correct_time_feature = 16'd17884;
            15'd5729: correct_time_feature = 16'd18772;
            15'd7514: correct_time_feature = 16'd24622;
            15'd7785: correct_time_feature = 16'd25510;
            15'd8486: correct_time_feature = 16'd27806;
            15'd10271: correct_time_feature = 16'd33656;
            15'd10430: correct_time_feature = 16'd34176;
            15'd10542: correct_time_feature = 16'd34544;
            15'd10701: correct_time_feature = 16'd35064;
            15'd10813: correct_time_feature = 16'd35432;
            15'd11243: correct_time_feature = 16'd36840;
            15'd12757: correct_time_feature = 16'd41802;
            15'd13028: correct_time_feature = 16'd42690;
            15'd13187: correct_time_feature = 16'd43210;
            15'd13299: correct_time_feature = 16'd43578;
            15'd13729: correct_time_feature = 16'd44986;
            15'd15673: correct_time_feature = 16'd51356;
            15'd15785: correct_time_feature = 16'd51724;
            15'd16215: correct_time_feature = 16'd53132;
            15'd16486: correct_time_feature = 16'd54020;
            15'd16598: correct_time_feature = 16'd54388;
            15'd18271: correct_time_feature = 16'd59870;
            15'd18542: correct_time_feature = 16'd60758;
            15'd18972: correct_time_feature = 16'd62166;
            15'd19084: correct_time_feature = 16'd62534;
            15'd19243: correct_time_feature = 16'd63054;
            default:
                correct_time_feature = base_value;
        endcase
    end
endfunction

    // ----------------------------------------
    // Main state machine
    // ----------------------------------------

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

                // ----------------------------
                // Register graph input
                // ----------------------------

                IDLE: begin

                    if (in_event.valid) begin

                        event_reg <= in_event;
                        edges_reg <= in_edges;

                        counter <= '0;
                        num_edges <= '0;

                        sum_t <= '0;
                        sum_f <= '0;

                        state <= ACCUMULATE;

                    end

                end

                // ----------------------------
                // Accumulate relative features
                // ----------------------------

                ACCUMULATE: begin

                    if (
                        edges_reg[counter]
                        .is_connected
                    ) begin

                        sum_t <= sum_t +
                            edges_reg[counter].dt;

                        sum_f <= sum_f +
                            channel_distance;

                        num_edges <=
                            num_edges + 1'b1;

                    end

                    if (counter == MAX_EDGES-1)

                        state <= CALCULATE_MEAN;

                    else

                        counter <= counter + 1'b1;

                end

                // ----------------------------
                // Rounded integer mean
                // ----------------------------

                CALCULATE_MEAN: begin

                    if (num_edges == 0) begin

                        mean_t <= '0;
                        mean_f <= '0;

                    end else begin

                        mean_t <=
                            (sum_t + num_edges/2)
                            / num_edges;

                        mean_f <=
                            (sum_f + num_edges/2)
                            / num_edges;

                    end

                    state <= QUANTIZE;

                end

                // ----------------------------
                // Feature quantization
                // ----------------------------

                QUANTIZE: begin

                    t_feature <= correct_time_feature(
                        mean_t,
                        quantize_feature(
                            mean_t,
                            T_RADIUS
                        )
                    );

                    f_feature <= quantize_feature(
                        mean_f,
                        F_RADIUS * SKIP_STEP
                    );
                    state <= SEND_OUTPUT;
                end
                // ----------------------------
                // Output valid graph
                // ----------------------------

                SEND_OUTPUT: begin

                    out_event <= event_reg;

                    out_event.valid <= 1'b1;

                    out_edges <= edges_reg;

                    state <= IDLE;

                end

                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

    // synthesis translate_off

    always @(posedge clk) begin

        if (!reset && busy && in_event.valid)

            $fatal(
                1,
                "feature_gen_tiny: Input received while busy"
            );

    end

    // synthesis translate_on

endmodule

