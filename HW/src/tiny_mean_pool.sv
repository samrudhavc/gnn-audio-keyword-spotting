`timescale 1ns/1ps

// One sample at a time. A sample is a nonempty sequence ending in in_last.
// Empty samples have no representation and produce no output. On overflow,
// drain through in_last and return out_error=1 with a zero vector.
module tiny_mean_pool #(
    parameter int CHANNELS=64,
    parameter int MAX_EVENTS=16384,
    parameter int COUNT_WIDTH=$clog2(MAX_EVENTS+1),
    parameter int SUM_WIDTH=$clog2(MAX_EVENTS*255+1)
)(
    input logic clk,reset,
    input logic in_valid,in_last,
    input logic [7:0] in_features[0:CHANNELS-1],
    output logic in_ready,
    output logic out_valid,
    input logic out_ready,
    output logic out_error,
    output logic [7:0] out_features[0:CHANNELS-1]
);
    typedef enum logic [1:0] {ACCUMULATE,DIVIDE,HOLD} state_t;
    state_t state;
    logic [SUM_WIDTH-1:0] sums[0:CHANNELS-1];
    logic [COUNT_WIDTH-1:0] count;
    logic overflow;
    integer channel_index;
    logic sum_overflow;
    logic [SUM_WIDTH:0] sum_extended;
    logic [SUM_WIDTH-1:0] quotient,remainder;
    logic [SUM_WIDTH:0] doubled_remainder;
    logic [SUM_WIDTH:0] rounded;
    assign in_ready=!reset && state==ACCUMULATE;
    assign out_valid=!reset && state==HOLD;
    always_comb begin
        sum_overflow=0;
        sum_extended=0;
        for(int i=0;i<CHANNELS;i++) begin
            sum_extended={1'b0,sums[i]}+in_features[i];
            if(sum_extended[SUM_WIDTH]) sum_overflow=1;
        end
        quotient=0; remainder=0; doubled_remainder=0; rounded=0;
        if(count!=0) begin
            quotient=sums[channel_index]/count;
            remainder=sums[channel_index]%count;
            doubled_remainder={1'b0,remainder}<<1;
            rounded={1'b0,quotient};
            if(doubled_remainder>count || (doubled_remainder==count && quotient[0])) rounded=rounded+1;
        end
    end
    always_ff @(posedge clk) begin
        if(reset) begin
            state<=ACCUMULATE; count<=0; overflow<=0; channel_index<=0; out_error<=0;
            for(int i=0;i<CHANNELS;i++) begin sums[i]<=0; out_features[i]<=0; end
        end else begin
            case(state)
                ACCUMULATE: if(in_valid && in_ready) begin
                    if(count>=MAX_EVENTS || sum_overflow || overflow) begin
                        overflow<=1;
                        if(in_last) begin
                            out_error<=1;
                            for(int i=0;i<CHANNELS;i++) out_features[i]<=0;
                            state<=HOLD;
                        end
                    end else begin
                        count<=count+1'b1;
                        for(int i=0;i<CHANNELS;i++) sums[i]<=sums[i]+in_features[i];
                        if(in_last) begin channel_index<=0; state<=DIVIDE; end
                    end
                end
                DIVIDE: begin
                    out_features[channel_index]<=rounded>255 ? 8'hff : rounded[7:0];
                    if(channel_index==CHANNELS-1) begin out_error<=0; state<=HOLD; end
                    else channel_index<=channel_index+1;
                end
                HOLD: if(out_ready) begin
                    state<=ACCUMULATE; count<=0; overflow<=0; out_error<=0;
                    for(int i=0;i<CHANNELS;i++) sums[i]<=0;
                end
                default: state<=ACCUMULATE;
            endcase
        end
    end
endmodule
