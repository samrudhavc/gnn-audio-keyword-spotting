`timescale 1ns / 1ps

module vector_multiplication_tiny #(
    parameter int INPUT_DIM = 4,
    parameter int PRECISION_IN = 16,
    parameter int PRECISION_WEIGHT = 16,
    parameter int PRECISION_OUT = 8,
    parameter int MULTIPLIER = 229,
    parameter int ZERO_POINT = 123
)(
    input logic clk,
    input logic reset,
    input logic in_valid,

    input logic signed [PRECISION_IN:0]
        feature_matrix [INPUT_DIM-1:0],

    input logic signed [PRECISION_WEIGHT:0]
        weight_matrix [INPUT_DIM-1:0],

    input logic signed [31:0] bias,

    output logic [PRECISION_OUT-1:0]
        output_matrix,

    output logic out_valid
);

    logic signed [63:0] accumulator;
    logic signed [95:0] product;
    logic signed [95:0] quotient;
    logic signed [95:0] result;

    logic [31:0] remainder;

    always_comb begin

        accumulator = {{32{bias[31]}}, bias};

        for (int i = 0; i < INPUT_DIM; i++) begin
            accumulator = accumulator +
                ($signed(feature_matrix[i]) *
                 $signed(weight_matrix[i]));
        end

        product = accumulator * $signed(MULTIPLIER);

        quotient = product >>> 32;
        remainder = product[31:0];

        // Round to nearest, ties to even
        if ((remainder > 32'h80000000) ||
            ((remainder == 32'h80000000) &&
             quotient[0])) begin

            quotient = quotient + 1;
        end

        result = quotient + ZERO_POINT;

        // Saturation
        if (result < 0)
            result = 0;
        else if (result > ((2**PRECISION_OUT)-1))
            result = (2**PRECISION_OUT)-1;

    end

    always_ff @(posedge clk) begin
        if (reset) begin
            output_matrix <= '0;
            out_valid <= 1'b0;
        end else begin
            out_valid <= in_valid;

            if (in_valid)
                output_matrix <=
                    result[PRECISION_OUT-1:0];
        end
    end

endmodule
