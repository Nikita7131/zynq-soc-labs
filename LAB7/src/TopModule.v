`timescale 1ns / 1ps
// Lab 7 on Smart ZYNQ SP: PS (Linux; EMIO UART, ENET0 via GMII->RGMII, USB0 device)
// + DE1-style I/O block on AXI (LEDR / HEX / SW / KEY + IRQ):
//   LEDR7..0 -> led1..led8 of the expansion board, LEDR9..8 -> LED2/LED1 of the core board
//   SW7..0   <- butt8..butt1,  KEY1..0 <- J20/K21,  HEX3..0 -> TM1637 indicator
// and the whole DE1-SoC panel (LEDR9..0, HEX5..0, KEY) on HDMI 800x600.
module TopModule(
    input        sys_clk,        // 50 MHz PL oscillator
    output [1:0] LED,            // LED1, LED2 of the core board (active high) = LEDR8, LEDR9
    output [7:0] LEDR,           // led1..led8 of the expansion board = LEDR0..LEDR7
    input  [1:0] KEY,            // K21, J20 (active low) = KEY0, KEY1
    input  [7:0] SW,             // butt1..butt8 (active low) = SW0..SW7
    inout        TM_CLK,         // TM1637 4-digit indicator = HEX3..HEX0
    inout        TM_DIO,
    output       MDIO_PHY_mdc,
    inout        MDIO_PHY_mdio_io,
    input  [3:0] RGMII_rd,
    input        RGMII_rx_ctl,
    input        RGMII_rxc,
    output [3:0] RGMII_td,
    output       RGMII_tx_ctl,
    output       RGMII_txc,
    input        UART_rxd,
    output       UART_txd,
    output [2:0] TMDS_DATA_p,
    output [2:0] TMDS_DATA_n,
    output [1:0] TMDS_CLK_p,     // [0] = N22 (board <= V1.2), [1] = N19 (V1.3)
    output [1:0] TMDS_CLK_n
);

wire [9:0]  ledr;
wire [47:0] hex;
wire [9:0]  key_state;

ZYNQ_CORE_wrapper zynq_u(
    .MDIO_PHY_0_mdc    (MDIO_PHY_mdc),
    .MDIO_PHY_0_mdio_io(MDIO_PHY_mdio_io),
    .RGMII_0_rd        (RGMII_rd),
    .RGMII_0_rx_ctl    (RGMII_rx_ctl),
    .RGMII_0_rxc       (RGMII_rxc),
    .RGMII_0_td        (RGMII_td),
    .RGMII_0_tx_ctl    (RGMII_tx_ctl),
    .RGMII_0_txc       (RGMII_txc),
    .UART_0_0_rxd      (UART_rxd),
    .UART_0_0_txd      (UART_txd),
    .key_n             (KEY),
    .sw                (~SW),
    .ledr              (ledr),
    .hex               (hex),
    .key_state         (key_state)
);

assign LED  = ledr[9:8];
assign LEDR = ledr[7:0];

// ---------------------------------------------------------------- HEX3..HEX0 on TM1637
reg [3:0] por = 4'hF;
always @(posedge sys_clk) por <= {por[2:0], 1'b0};
wire tm_clk_o, tm_dio_o;
tm1637 #(.CLK_HZ(50_000_000)) u_tm (
    .clk(sys_clk), .rst(por[3]),
    .segs({hex[31:24], hex[23:16], hex[15:8], hex[7:0]}), .brightness(3'd7),
    .clk_o(tm_clk_o), .dio_o(tm_dio_o)
);
assign TM_CLK = tm_clk_o ? 1'bz : 1'b0;   // open drain
assign TM_DIO = tm_dio_o ? 1'bz : 1'b0;

// ---------------------------------------------------------------- HDMI clocks
wire clk_fb, clk_pix_mmcm, clk_ser_mmcm, mmcm_locked;
wire pix_clk, ser_clk;

MMCME2_BASE #(
    .CLKIN1_PERIOD(20.0),
    .CLKFBOUT_MULT_F(20.0),      // VCO 1000 MHz
    .CLKOUT0_DIVIDE_F(25.0),     // 40 MHz pixel clock (800x600@60)
    .CLKOUT1_DIVIDE(5),          // 200 MHz = 5 x pixel (DDR serializer)
    .DIVCLK_DIVIDE(1)
) u_mmcm (
    .CLKIN1(sys_clk), .CLKFBIN(clk_fb), .CLKFBOUT(clk_fb),
    .CLKOUT0(clk_pix_mmcm), .CLKOUT1(clk_ser_mmcm),
    .CLKOUT0B(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
    .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB(),
    .LOCKED(mmcm_locked), .PWRDWN(1'b0), .RST(1'b0)
);
BUFG u_bufg_pix (.I(clk_pix_mmcm), .O(pix_clk));
BUFG u_bufg_ser (.I(clk_ser_mmcm), .O(ser_clk));

reg [3:0] rst_pipe = 4'hF;
always @(posedge pix_clk or negedge mmcm_locked)
    if (!mmcm_locked) rst_pipe <= 4'hF;
    else              rst_pipe <= {rst_pipe[2:0], 1'b0};
wire vid_rst = rst_pipe[3];

// ---------------------------------------------------------------- panel + DVI
wire [7:0] r, g, b;
wire hs, vs, de;

hdmi_panel u_panel (
    .pix_clk(pix_clk), .ledr_a(ledr), .hex_a(hex), .key_a(key_state),
    .red(r), .green(g), .blue(b), .hsync(hs), .vsync(vs), .de(de)
);

dvi_tx u_dvi (
    .pix_clk(pix_clk), .ser_clk(ser_clk), .rst(vid_rst),
    .red(r), .green(g), .blue(b), .hsync(hs), .vsync(vs), .de(de),
    .tmds_data_p(TMDS_DATA_p), .tmds_data_n(TMDS_DATA_n),
    .tmds_clk_p(TMDS_CLK_p), .tmds_clk_n(TMDS_CLK_n)
);

endmodule
