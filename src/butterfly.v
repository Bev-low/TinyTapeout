`default_nettype none
// Forward CT butterfly, ordinary unsigned residues (NOT Montgomery).
// a,b,w must be in 0..3328. Fixed 24 multiply clocks + 1 result clock.
module butterfly (
    input wire clk, rst_n, ena, start,
    input wire [11:0] a, b, w,
    output reg [11:0] x, y,
    output reg done
);

    reg [11:0] ar, br, wr, acc;
    reg [3:0] bit_count;
    reg [1:0] state;
    localparam IDLE=2'd0, DOUBLE=2'd1, ADD=2'd2, FINISH=2'd3;
    // Share the multiply accumulator adder between doubling and adding b.
    
    wire [11:0] addend = (state == DOUBLE) ? acc : (wr[11] ? br : 12'd0);
    wire [12:0] sum = {1'b0,acc} + {1'b0,addend};
    wire [12:0] reduced = (sum >= 13'd3329) ? sum - 13'd3329 : sum;
    wire [12:0] xs = {1'b0,ar} + {1'b0,acc};
    wire [12:0] xr = (xs >= 13'd3329) ? xs - 13'd3329 : xs;
    wire [12:0] ys = {1'b0,ar} + 13'd3329 - {1'b0,acc};
    wire [12:0] yr = (ys >= 13'd3329) ? ys - 13'd3329 : ys;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ar<=0; br<=0; wr<=0; acc<=0; bit_count<=0;
            state<=IDLE; x<=0; y<=0; done<=0;
        end else if (ena) begin
            done <= 0;
            case (state)
                IDLE: if (start) begin
                    ar<=a; br<=b; wr<=w; acc<=0; bit_count<=0; state<=DOUBLE;
                end
                DOUBLE: begin acc<=reduced[11:0]; state<=ADD; end
                ADD: begin
                    acc<=reduced[11:0]; wr<={wr[10:0],1'b0};
                    if (bit_count==11) state<=FINISH;
                    else begin bit_count<=bit_count+1'b1; state<=DOUBLE; end
                end
                FINISH: begin x<=xr[11:0]; y<=yr[11:0]; done<=1; state<=IDLE; end
                default: state<=IDLE;
            endcase
        end
    end
endmodule
