`timescale 1ns/1ps

// Experimental synchronous payload memory for Tiny Conv2.  The payload is
// deliberately not reset; validity is reset/cleared independently.  Reads
// are registered and read-first on a same-address read/write collision.
module conv2_context_memory_bram #(
    parameter int DEPTH = 700,
    parameter int DATA_WIDTH = 64,
    parameter int ADDR_WIDTH = $clog2(DEPTH)
) (
    input logic clk,
    input logic reset,
    input logic clear_valid,
    input logic write_enable,
    input logic [ADDR_WIDTH-1:0] write_address,
    input logic [DATA_WIDTH-1:0] write_data,
    input logic read_enable,
    input logic [ADDR_WIDTH-1:0] read_address,
    output logic address_valid,
    output logic [DATA_WIDTH-1:0] read_data,
    output logic read_valid
);
    (* ram_style = "block" *) logic [DATA_WIDTH-1:0] payload_mem [0:DEPTH-1];
    logic [DEPTH-1:0] valid_bits;

    // This asynchronous validity lookup is control only. Payload data always
    // comes from the registered BRAM read port. It lets SELECT_EDGE retain
    // the original skip timing for connected edges with no valid context.
    always_comb begin
        address_valid = 1'b0;
        if (int'(read_address) < DEPTH)
            address_valid = valid_bits[read_address];
    end

    always_ff @(posedge clk) begin
        if (!reset && write_enable)
            payload_mem[write_address] <= write_data;

        if (reset) begin
            valid_bits <= '0;
            read_valid <= 1'b0;
        end else begin
            if (clear_valid)
                valid_bits <= '0;
            else if (write_enable)
                valid_bits[write_address] <= 1'b1;

            if (read_enable) begin
                read_data <= payload_mem[read_address];
                read_valid <= valid_bits[read_address];
            end else begin
                read_valid <= 1'b0;
            end
        end
    end
endmodule
