/*
 * Copyright (c) 2024 Uri Shaked
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_bev_low_ntt_butterfly(
  input  wire [7:0] ui_in,    // Dedicated inputs
  output wire [7:0] uo_out,   // Dedicated outputs
  input  wire [7:0] uio_in,   // IOs: Input path
  output wire [7:0] uio_out,  // IOs: Output path
  output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
  input  wire       ena,      // always 1 when the design is powered, so you can ignore it
  input  wire       clk,      // clock
  input  wire       rst_n     // reset_n - low to reset
);

reg [11:0] a;
reg [11:0] b;


endmodule
`default_nettype none
module tt_um_bev_low_ntt_butterfly (
    input wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input wire [7:0] uio_in,
    output wire [7:0] uio_out, uio_oe,
    input wire ena, clk, rst_n
);
    // One shared 24-bit packet register, input and output MSB byte first.
    reg [23:0] packet;
    wire shift_in, shift_out, capture, start, done, busy, valid, ready;
    wire [6:0] k;
    wire [11:0] w, x, y;
    
    // All unsigned 12-bit input values are accepted and canonicalized.
    wire [11:0] a = packet[23:12] >= 12'd3329 ? packet[23:12]-12'd3329 : packet[23:12];
    wire [11:0] b = packet[11:0] >= 12'd3329 ? packet[11:0]-12'd3329 : packet[11:0];
    
    control ctrl(.clk(clk),.rst_n(rst_n),.ena(ena),.strobe(uio_in[3]),
        .cmd(uio_in[2:0]),.index_in(ui_in[6:0]),.bf_done(done),.k(k),
        .shift_in(shift_in),.shift_out(shift_out),.capture(capture),
        .start(start),.busy(busy),.valid(valid),.ready(ready));
    
    twiddle_rom rom(.k(k),.zeta(w));
    
    butterfly bf(.clk(clk),.rst_n(rst_n),.ena(ena),.start(start),
        .a(a),.b(b),.w(w),.x(x),.y(y),.done(done));
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) packet<=0;
        else if (ena) begin
            if (capture) packet<={x,y};
            else if (shift_in) packet<={packet[15:0],ui_in};
            else if (shift_out) packet<={packet[15:0],8'd0};
        end
    end
    
    assign uo_out = valid ? packet[23:16] : 8'd0;
    
    // Low nibble is ALWAYS input; high nibble is status output.
    assign uio_oe = 8'hf0;
    assign uio_out = {1'b0,ready,valid,busy,4'b0000};
    wire unused = &{1'b0,uio_in[7:4],ui_in[7]};
endmodule
