`default_nettype none
module control (
    input wire clk, rst_n, ena, strobe,
    input wire [2:0] cmd,
    input wire [6:0] index_in,
    input wire bf_done,
    output reg [6:0] k,
    output reg inverse,
    output wire shift_in, shift_out, capture, start,
    output wire busy, valid, ready
);
    localparam IDLE=3'd0, LOAD=3'd1, LAUNCH=3'd2, WAIT_BF=3'd3, OUTPUT=3'd4;
    reg [2:0] state;
    reg [1:0] count;
    wire accept = ena && strobe;
    assign shift_in = accept && cmd==3'd2 && state==LOAD;
    assign shift_out = accept && cmd==3'd4 && state==OUTPUT;
    assign capture = ena && state==WAIT_BF && bf_done;
    assign start = ena && state==LAUNCH;
    assign busy = state==LAUNCH || state==WAIT_BF;
    assign valid = state==OUTPUT;
    assign ready = state==IDLE || state==LOAD;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin state<=IDLE; count<=0; k<=7'd1; inverse<=0; end
        else if (ena) begin
            case (state)
                IDLE: if (accept) begin
                    if (cmd==3'd1 || cmd==3'd5) begin
                        state<=LOAD; count<=0; inverse<=(cmd==3'd5);
                    end
                    if (cmd==3'd3) k<=index_in;
                end
                LOAD: if (accept) begin
                    if (cmd==3'd1 || cmd==3'd5) begin
                        count<=0; inverse<=(cmd==3'd5); // restart packet/mode
                    end
                    else if (cmd==3'd2) begin
                        if (count==2) begin state<=LAUNCH; count<=0; end
                        else count<=count+1'b1;
                    end
                end
                LAUNCH: state<=WAIT_BF;
                WAIT_BF: if (bf_done) begin state<=OUTPUT; count<=0; end
                OUTPUT: if (shift_out) begin
                    if (count==2) begin state<=IDLE; count<=0; end
                    else count<=count+1'b1;
                end
                default: begin state<=IDLE; count<=0; end
            endcase
        end
    end
endmodule
`default_nettype wire
