`default_nettype none
// 64-entry combinational base ROM. k is the original index's low 6 bits.
// bitreverse7 uses a zero high bit: base[k] = 17^bitreverse7(k) mod 3329.
// Butterfly uses original index bit 6 to select base or 17*base mod 3329.
module twiddle_rom(input wire [5:0] k, output reg [11:0] zeta);
    always @* begin
        case (k)
            6'd0: zeta = 12'd1;
            6'd1: zeta = 12'd1729;
            6'd2: zeta = 12'd2580;
            6'd3: zeta = 12'd3289;
            6'd4: zeta = 12'd2642;
            6'd5: zeta = 12'd630;
            6'd6: zeta = 12'd1897;
            6'd7: zeta = 12'd848;
            6'd8: zeta = 12'd1062;
            6'd9: zeta = 12'd1919;
            6'd10: zeta = 12'd193;
            6'd11: zeta = 12'd797;
            6'd12: zeta = 12'd2786;
            6'd13: zeta = 12'd3260;
            6'd14: zeta = 12'd569;
            6'd15: zeta = 12'd1746;
            6'd16: zeta = 12'd296;
            6'd17: zeta = 12'd2447;
            6'd18: zeta = 12'd1339;
            6'd19: zeta = 12'd1476;
            6'd20: zeta = 12'd3046;
            6'd21: zeta = 12'd56;
            6'd22: zeta = 12'd2240;
            6'd23: zeta = 12'd1333;
            6'd24: zeta = 12'd1426;
            6'd25: zeta = 12'd2094;
            6'd26: zeta = 12'd535;
            6'd27: zeta = 12'd2882;
            6'd28: zeta = 12'd2393;
            6'd29: zeta = 12'd2879;
            6'd30: zeta = 12'd1974;
            6'd31: zeta = 12'd821;
            6'd32: zeta = 12'd289;
            6'd33: zeta = 12'd331;
            6'd34: zeta = 12'd3253;
            6'd35: zeta = 12'd1756;
            6'd36: zeta = 12'd1197;
            6'd37: zeta = 12'd2304;
            6'd38: zeta = 12'd2277;
            6'd39: zeta = 12'd2055;
            6'd40: zeta = 12'd650;
            6'd41: zeta = 12'd1977;
            6'd42: zeta = 12'd2513;
            6'd43: zeta = 12'd632;
            6'd44: zeta = 12'd2865;
            6'd45: zeta = 12'd33;
            6'd46: zeta = 12'd1320;
            6'd47: zeta = 12'd1915;
            6'd48: zeta = 12'd2319;
            6'd49: zeta = 12'd1435;
            6'd50: zeta = 12'd807;
            6'd51: zeta = 12'd452;
            6'd52: zeta = 12'd1438;
            6'd53: zeta = 12'd2868;
            6'd54: zeta = 12'd1534;
            6'd55: zeta = 12'd2402;
            6'd56: zeta = 12'd2647;
            6'd57: zeta = 12'd2617;
            6'd58: zeta = 12'd1481;
            6'd59: zeta = 12'd648;
            6'd60: zeta = 12'd2474;
            6'd61: zeta = 12'd3110;
            6'd62: zeta = 12'd1227;
            6'd63: zeta = 12'd910;
            default: zeta = 12'd1;
        endcase
    end
endmodule
`default_nettype wire
