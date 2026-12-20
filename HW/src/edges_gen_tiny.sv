`timescale 1ns / 1ps

import graph_pkg::*;

module edges_gen_tiny (
    input logic clk,
    input logic reset,

    input event_type in_event,

    output event_type out_event,
    output edge_type [MAX_EDGES-1:0] out_edges,

    output logic busy
);

    // -----------------------------------------
    // State machine
    // -----------------------------------------

    typedef enum logic [2:0] {
        IDLE,
        READ_CONTEXT,
        CHECK_EDGE,
        UPDATE_CONTEXT,
        SEND_OUTPUT
    } state_type;

    state_type state;

    // -----------------------------------------
    // Context memory
    // -----------------------------------------

    (* ram_style = "block" *)
    logic [T_WIDTH-1:0]
        context_time [0:NUM_CHANNEL-1];

    logic [NUM_CHANNEL-1:0] context_valid;

    // -----------------------------------------
    // Internal registers
    // -----------------------------------------

    event_type event_reg;

    edge_type [MAX_EDGES-1:0] edges_reg;

    logic [$clog2(MAX_EDGES)-1:0] counter;

    logic [T_WIDTH-1:0] neighbour_time;
    logic neighbour_valid;

    logic signed [F_WIDTH+1:0] candidate_channel;
    logic signed [F_WIDTH+1:0] channel_offset;

    logic candidate_valid;

    logic [T_WIDTH-1:0] time_difference;

    // -----------------------------------------
    // Candidate channel calculation
    //
    // Preserve original RTL edge-slot ordering:
    //
    // Slots 0..10  : 0, +10, ... +100
    // Slots 11..20 : -100, -90, ... -10
    // -----------------------------------------

    always_comb begin

        if (counter <= F_RADIUS)
            channel_offset =
                int'(counter) * SKIP_STEP;
        else
            channel_offset =
                (int'(counter) - MAX_EDGES)
                * SKIP_STEP;

        candidate_channel =
            $signed({1'b0, event_reg.f})
            + channel_offset;

        candidate_valid =
            (candidate_channel >= 0) &&
            (candidate_channel < NUM_CHANNEL);

    end

    assign time_difference =
        event_reg.t - neighbour_time;

    assign busy = (state != IDLE);

    // -----------------------------------------
    // Main state machine
    // -----------------------------------------

    always_ff @(posedge clk) begin

        if (reset) begin

            state <= IDLE;

            context_valid <= '0;

            event_reg <= '0;
            edges_reg <= '0;

            out_event <= '0;
            out_edges <= '0;

            counter <= '0;

            neighbour_time <= '0;
            neighbour_valid <= 1'b0;

        end else begin

            out_event.valid <= 1'b0;

            case (state)

                // -----------------------------
                // Accept a new event
                // -----------------------------

                IDLE: begin

                    if (in_event.valid) begin

                        event_reg <= in_event;
                        edges_reg <= '0;

                        counter <= '0;

                        state <= READ_CONTEXT;

                    end

                end

                // -----------------------------
                // Read candidate context
                // -----------------------------

                READ_CONTEXT: begin

                    if (candidate_valid) begin

                        neighbour_time <=
                            context_time[
                                candidate_channel
                            ];

                        neighbour_valid <=
                            context_valid[
                                candidate_channel
                            ];

                    end else begin

                        neighbour_time <= '0;
                        neighbour_valid <= 1'b0;

                    end

                    state <= CHECK_EDGE;

                end

                // -----------------------------
                // Check temporal connection
                // -----------------------------

                CHECK_EDGE: begin

                    if (
                        neighbour_valid &&
                        candidate_valid &&
                        (event_reg.t >= neighbour_time) &&
                        (time_difference <= T_RADIUS)
                    ) begin

                        edges_reg[counter].dt <=
                            time_difference;

                        edges_reg[counter].is_connected
                            <= 1'b1;

                    end else begin

                        edges_reg[counter] <= '0;

                    end

                    if (counter == MAX_EDGES-1) begin

                        state <= UPDATE_CONTEXT;

                    end else begin

                        counter <= counter + 1'b1;

                        state <= READ_CONTEXT;

                    end

                end

                // -----------------------------
                // Update latest event
                // -----------------------------

                UPDATE_CONTEXT: begin

                    if (event_reg.f < NUM_CHANNEL) begin

                        context_time[event_reg.f]
                            <= event_reg.t;

                        context_valid[event_reg.f]
                            <= 1'b1;

                    end

                    state <= SEND_OUTPUT;

                end

                // -----------------------------
                // Send graph output
                // -----------------------------

                SEND_OUTPUT: begin

                    out_event <= event_reg;
                    out_event.valid <= 1'b1;

                    out_edges <= edges_reg;

                    // Clear context after the final
                    // event of an audio sample.

                    if (event_reg.is_last)
                        context_valid <= '0;

                    state <= IDLE;

                end

                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

    // -----------------------------------------
    // Simulation safety check
    // -----------------------------------------

    // synthesis translate_off

    always @(posedge clk) begin

        if (!reset && busy && in_event.valid) begin

            $fatal(
                1,
                "edges_gen_tiny: Input received while busy"
            );

        end

    end

    // synthesis translate_on

endmodule
