`default_nettype none
// Forward CT butterfly, ordinary unsigned residues modulo 3329.
// a,b accept 0..4095. w is the canonical ROM base for k[5:0].
// twiddle_hi is k[6]: effective twiddle = (twiddle_hi ? 17*w : w) mod Q.
// All inputs are latched on start. Fixed 33 active clocks after start:
// 2 normalization + 5 twiddle reconstruction + 24 multiply + 2 result.
// x/y are valid when done asserts and remain stable until the next start.
module butterfly (
    input wire clk, rst_n, ena, start,
    input wire [11:0] a, b, w,
    input wire twiddle_hi,
    output wire [11:0] x, y,
    output reg done
);
    // Register lifetimes:
    // ar holds A during multiplication/X calculation, then holds Y.
    // br holds B during multiplication, then holds X.
    // No separate x/y output register bank is required.
    reg [11:0] ar, br, wr, acc;
    reg [3:0] bit_count;
    reg high_index;
    reg [3:0] state;
    localparam IDLE=4'd0, NORM_A=4'd1, NORM_B=4'd2,
               TW_DOUBLE=4'd3, TW_ADD=4'd4, DOUBLE=4'd5,
               ADD=4'd6, OUT_X=4'd7, OUT_Y=4'd8;

    wire result_phase = (state==OUT_X) || (state==OUT_Y);
    wire normalizing = (state==NORM_A) || (state==NORM_B);
    wire doubling = (state==DOUBLE) || (state==TW_DOUBLE);
    wire subtract = (state==OUT_Y);
    wire [11:0] lhs = (state==NORM_B) ? br :
                      ((result_phase || state==NORM_A) ? ar : acc);
    wire [11:0] rhs = normalizing ? 12'd0 :
                      ((result_phase || doubling) ? acc :
                      ((state==TW_ADD) ? wr : (wr[11] ? br : 12'd0)));

    // One shared add/subtract datapath. Two's-complement subtraction uses
    // the SAME adder as addition, including its carry-in.
    wire [12:0] rhs_adjusted = {1'b0,rhs} ^ {13{subtract}};
    wire [12:0] raw = {1'b0,lhs} + rhs_adjusted + {12'b0,subtract};

    // One shared correction adder. 4863 = 8192-3329, the 13-bit -Q.
    // Addition: raw is in [0,6656]; normalization raw is at most 4095.
    // corrected[12] detects raw-Q < 0 in both cases.
    // Subtraction: raw encodes [-3328,3328]; raw[12] detects a borrow.
    wire [12:0] correction = subtract ? 13'd3329 : 13'd4863;
    wire [12:0] corrected = raw + correction;
    wire use_corrected = subtract ? raw[12] : !corrected[12];
    wire [11:0] reduced = use_corrected ? corrected[11:0] : raw[11:0];

    assign x = br;
    assign y = ar;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ar<=0; br<=0; wr<=0; acc<=0; bit_count<=0;
            state<=IDLE; done<=0; high_index<=0;
        end else if (ena) begin
            done<=0;
            case (state)
                IDLE: if (start) begin
                    ar<=a; br<=b; wr<=w; acc<=w;
                    high_index<=twiddle_hi;
                    bit_count<=0; state<=NORM_A;
                end
                NORM_A: begin
                    ar<=reduced; state<=NORM_B;
                end
                NORM_B: begin
                    br<=reduced; state<=TW_DOUBLE;
                end
                TW_DOUBLE: begin
                    // Four modular doublings: base -> 16*base mod Q.
                    acc<=reduced;
                    if (bit_count==3) state<=TW_ADD;
                    else bit_count<=bit_count+1'b1;
                end
                TW_ADD: begin
                    // Add the original base to get 17*base mod Q.
                    // Both index halves take the same number of clocks.
                    wr<=high_index ? reduced : wr;
                    acc<=0; bit_count<=0; state<=DOUBLE;
                end
                DOUBLE: begin
                    acc<=reduced; state<=ADD;
                end
                ADD: begin
                    acc<=reduced; wr<={wr[10:0],1'b0};
                    if (bit_count==11) state<=OUT_X;
                    else begin bit_count<=bit_count+1'b1; state<=DOUBLE; end
                end
                OUT_X: begin
                    // B is dead now. Reuse its register to retain X.
                    br<=reduced; state<=OUT_Y;
                end
                OUT_Y: begin
                    // A is dead now. Reuse its register to retain Y.
                    ar<=reduced; done<=1; state<=IDLE;
                end
                default: state<=IDLE;
            endcase
        end
    end
endmodule
`default_nettype wire
