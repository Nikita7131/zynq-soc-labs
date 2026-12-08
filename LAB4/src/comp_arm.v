// Top level comp_arm.v (Lab 4): the Computer_System with the ARM (PS7) and the
// FPGA components, wired to the Smart ZYNQ SP board.
//   SW (Slider_Switches) -> butt1..butt8      LEDR -> led1..led8
//   HEX3..HEX0           -> TM1637 module (HW-069), raw segments as on DE1-SoC
//   UART0 (EMIO)         -> USB-UART of the board
module comp_arm #(
    parameter SW_ACTIVE_LOW = 1
)(
    input         CLOCK_50,
    input  [7:0]  SW,
    output [7:0]  LEDR,
    inout         TM_CLK,
    inout         TM_DIO,
    input         UART_rxd,
    output        UART_txd,
    // HPS DDR3 and fixed MIO
    inout  [14:0] DDR_addr,
    inout  [2:0]  DDR_ba,
    inout         DDR_cas_n,
    inout         DDR_ck_n,
    inout         DDR_ck_p,
    inout         DDR_cke,
    inout         DDR_cs_n,
    inout  [3:0]  DDR_dm,
    inout  [31:0] DDR_dq,     // the board uses DQ[15:0]
    inout  [3:0]  DDR_dqs_n,
    inout  [3:0]  DDR_dqs_p,
    inout         DDR_odt,
    inout         DDR_ras_n,
    inout         DDR_reset_n,
    inout         DDR_we_n,
    inout         FIXED_IO_ddr_vrn,
    inout         FIXED_IO_ddr_vrp,
    inout  [53:0] FIXED_IO_mio,
    inout         FIXED_IO_ps_clk,
    inout         FIXED_IO_ps_porb,
    inout         FIXED_IO_ps_srstb
);
    wire        sys_clk;
    wire [31:0] hex;

    Computer_System_wrapper The_System (
        .system_pll_ref_clk (CLOCK_50),
        .slider_switches    (SW_ACTIVE_LOW ? ~SW : SW),
        .leds               (LEDR),
        .hex3_hex0          (hex),
        .sys_clk            (sys_clk),
        .UART_0_rxd         (UART_rxd),
        .UART_0_txd         (UART_txd),
        .DDR_addr(DDR_addr), .DDR_ba(DDR_ba), .DDR_cas_n(DDR_cas_n),
        .DDR_ck_n(DDR_ck_n), .DDR_ck_p(DDR_ck_p), .DDR_cke(DDR_cke),
        .DDR_cs_n(DDR_cs_n), .DDR_dm(DDR_dm), .DDR_dq(DDR_dq),
        .DDR_dqs_n(DDR_dqs_n), .DDR_dqs_p(DDR_dqs_p), .DDR_odt(DDR_odt),
        .DDR_ras_n(DDR_ras_n), .DDR_reset_n(DDR_reset_n), .DDR_we_n(DDR_we_n),
        .FIXED_IO_ddr_vrn(FIXED_IO_ddr_vrn), .FIXED_IO_ddr_vrp(FIXED_IO_ddr_vrp),
        .FIXED_IO_mio(FIXED_IO_mio), .FIXED_IO_ps_clk(FIXED_IO_ps_clk),
        .FIXED_IO_ps_porb(FIXED_IO_ps_porb), .FIXED_IO_ps_srstb(FIXED_IO_ps_srstb)
    );

    // HEX register bytes: bit k = segment k, 1 = on (DE1-SoC format = TM1637 format)
    reg [3:0] por = 4'hF;
    always @(posedge sys_clk) por <= {por[2:0], 1'b0};
    wire clk_o, dio_o;
    tm1637 #(.CLK_HZ(100_000_000)) u_tm (
        .clk(sys_clk), .rst(por[3]),
        .segs({1'b0, hex[30:24], 1'b0, hex[22:16], 1'b0, hex[14:8], 1'b0, hex[6:0]}),
        .brightness(3'd7), .clk_o(clk_o), .dio_o(dio_o)
    );
    assign TM_CLK = clk_o ? 1'bz : 1'b0;
    assign TM_DIO = dio_o ? 1'bz : 1'b0;
endmodule
