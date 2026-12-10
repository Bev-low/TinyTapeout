`default_nettype none
// Forward CT butterfly, ordinary unsigned residues modulo 3329.
// a,b,w must be canonical (0..3328); project.v normalizes a and b.
// 24 multiplication clocks + 2 result clocks after accepting start.
// x/y are valid when done asserts and remain stable until the next start.
module butterfly (
    input wire clk, rst_n, ena, start,
    input wire [11:0] a, b, w,
    output wire [11:0] x, y,
    output reg done
);
    // Register lifetimes:
    // ar holds A during multiplication/X calculation, then holds Y.
    // br holds B during multiplication, then holds X.
    // No separate x/y output register bank is required.
    reg [11:0] ar, br, wr, acc;
    reg [3:0] bit_count;
    reg [2:0] state;
    localparam IDLE=3'd0, DOUBLE=3'd1, ADD=3'd2,
               OUT_X=3'd3, OUT_Y=3'd4;

    wire result_phase = (state==OUT_X) || (state==OUT_Y);
    wire subtract = (state==OUT_Y);
    wire [11:0] lhs = result_phase ? ar : acc;
    wire [11:0] rhs = result_phase ? acc :
                      ((state==DOUBLE) ? acc : (wr[11] ? br : 12'd0));

    // One shared add/subtract datapath. Two's-complement subtraction uses
    // the SAME adder as addition, including its carry-in.
    wire [12:0] rhs_adjusted = {1'b0,rhs} ^ {13{subtract}};
    wire [12:0] raw = {1'b0,lhs} + rhs_adjusted + {12'b0,subtract};

    // One shared correction adder. 4863 = 8192-3329, the 13-bit -Q.
    // Addition: raw is in [0,6656]; corrected[12] detects raw-Q < 0.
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
            state<=IDLE; done<=0;
        end else if (ena) begin
            done<=0;
            case (state)
                IDLE: if (start) begin
                    ar<=a; br<=b; wr<=w; acc<=0;
                    bit_count<=0; state<=DOUBLE;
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