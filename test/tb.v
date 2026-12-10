`default_nettype none
`timescale 1ns / 1ps
// Cocotb drives these signals. No autonomous clock or test sequence here.
module tb ();
    reg clk;
    reg rst_n;
    reg ena;
    reg [7:0] ui_in;
    reg [7:0] uio_in;
    wire [7:0] uo_out;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

`ifdef GL_TEST
    // Matches the SKY130-style gate-level wrapper supplied by the user.
    // Use the selected shuttle's template if power port names differ.
    wire VPWR = 1'b1;
    wire VGND = 1'b0;
`endif

    tt_um_bev_low_ntt_butterfly user_project (
`ifdef GL_TEST
        .VPWR(VPWR),
        .VGND(VGND),
`endif
        .ui_in(ui_in), .uo_out(uo_out),
        .uio_in(uio_in), .uio_out(uio_out), .uio_oe(uio_oe),
        .ena(ena), .clk(clk), .rst_n(rst_n)
    );
    // Optional VCD; do not label a VCD as FST just by changing its suffix.
`ifdef DUMP_WAVES
    initial begin
        $dumpfile("tb.vcd");
        $dumpvars(0, tb);
    end
`endif
endmodule
`default_nettype wire