// Top level, as component_tutorial.v in the Lab 2 tutorial.
// The DE1-SoC HEX displays are replaced by a 4-digit TM1637 module (HW-069):
//   to_HEX[3:0] -> HEX0 = rightmost digit ... to_HEX[15:12] -> HEX3 = leftmost.
// DIGITS = 3: like the tutorial (HEX0..HEX2, the leftmost digit stays dark);
// DIGITS = 4: self-study task 1, all digits of the module.
module component_tutorial #(
    parameter DIGITS = 4,
    parameter SW_ACTIVE_LOW = 1             // board buttons pull the pin low
)(
    input        CLOCK_50,
    input  [0:0] KEY,
    input  [7:0] SW,                        // butt1..butt8 (task 2)
    output [7:0] LEDR,                      // low byte of the register
    inout        TM_CLK,
    inout        TM_DIO
);
    wire [31:0] to_HEX;

    embedded_system_wrapper U0 (
        .clk_50   (CLOCK_50),
        .reset_n  (KEY[0]),
        .switches (SW_ACTIVE_LOW ? ~SW : SW),
        .to_hex   (to_HEX)
    );

    wire [0:6] HEX0, HEX1, HEX2, HEX3;
    hex7seg h0 (to_HEX[3:0],   HEX0);
    hex7seg h1 (to_HEX[7:4],   HEX1);
    hex7seg h2 (to_HEX[11:8],  HEX2);
    hex7seg h3 (to_HEX[15:12], HEX3);

    // DE1 segment order/polarity (display[k] = segment k, 0 = on) ->
    // TM1637 byte (bit k = segment k, 1 = on)
    function [7:0] tm_byte(input [0:6] d);
        tm_byte = {1'b0, ~d[6], ~d[5], ~d[4], ~d[3], ~d[2], ~d[1], ~d[0]};
    endfunction

    wire [31:0] segs = {(DIGITS > 3) ? tm_byte(HEX3) : 8'h00,
                        tm_byte(HEX2), tm_byte(HEX1), tm_byte(HEX0)};

    wire clk_o, dio_o;
    tm1637 #(.CLK_HZ(50_000_000)) u_tm (
        .clk(CLOCK_50), .rst(~KEY[0]), .segs(segs), .brightness(3'd7),
        .clk_o(clk_o), .dio_o(dio_o)
    );
    // open drain: drive 0 or let the module's pull-up hold the line high
    assign TM_CLK = clk_o ? 1'bz : 1'b0;
    assign TM_DIO = dio_o ? 1'bz : 1'b0;

    assign LEDR = to_HEX[7:0];
endmodule
