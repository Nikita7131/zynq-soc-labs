// MKR top level: MicroBlaze system (mkr_system) on the Smart ZYNQ SP.
//   CLOCK_50 M19, KEY[0] K21 = reset_n, LEDR = led1..led8,
//   UART (AXI UART Lite) <-> board USB-UART, HEX3..HEX0 -> TM1637 (HW-069)
module mkr_top (
    input        CLOCK_50,
    input  [0:0] KEY,
    output [7:0] LEDR,
    input        UART_rxd,
    output       UART_txd,
    inout        TM_CLK,
    inout        TM_DIO
);
    wire [31:0] hex;

    mkr_system_wrapper U0 (
        .clk_50   (CLOCK_50),
        .reset_n  (KEY[0]),
        .leds     (LEDR),
        .hex      (hex),
        .UART_rxd (UART_rxd),
        .UART_txd (UART_txd)
    );

    // HEX register: one byte per digit, bit k = segment k (a..g), 1 = on;
    // this is also the TM1637 segment order, HEX3 = leftmost digit
    wire clk_o, dio_o;
    tm1637 #(.CLK_HZ(50_000_000)) u_tm (
        .clk(CLOCK_50), .rst(~KEY[0]),
        .segs({1'b0, hex[30:24], 1'b0, hex[22:16], 1'b0, hex[14:8], 1'b0, hex[6:0]}),
        .brightness(3'd7), .clk_o(clk_o), .dio_o(dio_o)
    );
    assign TM_CLK = clk_o ? 1'bz : 1'b0;      // open drain
    assign TM_DIO = dio_o ? 1'bz : 1'b0;
endmodule
