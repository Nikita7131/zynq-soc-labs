// Top level of the Lab 6 video system: ARM Cortex-A9 (PS, USB0 = the "camera" link)
// + DE1-style parallel ports (as in Lab 3) + video_sys (video in, edge detection,
// pixel buffer) + HDMI 640x480@60 (TMDS straight from the PL) + UART0 (EMIO).
//   LEDR7..0  -> led8..led1           SW7..0 -> butt8..butt1 (1 = pressed)
//   KEY0/KEY1 -> on-board keys K21/J20 (interrupts through IRQ_F2P)
//   HEX3..0   -> 4-digit TM1637 module (HW-069); HEX5/HEX4 have no digits here
module video_system #(
    parameter SW_ACTIVE_LOW = 1             // board buttons pull the pin low
)(
    // PS DDR and fixed MIO
    inout  [14:0] DDR_addr,
    inout  [2:0]  DDR_ba,
    inout         DDR_cas_n,
    inout         DDR_ck_n,
    inout         DDR_ck_p,
    inout         DDR_cke,
    inout         DDR_cs_n,
    inout  [1:0]  DDR_dm,
    inout  [15:0] DDR_dq,
    inout  [1:0]  DDR_dqs_n,
    inout  [1:0]  DDR_dqs_p,
    inout         DDR_odt,
    inout         DDR_ras_n,
    inout         DDR_reset_n,
    inout         DDR_we_n,
    inout         FIXED_IO_ddr_vrn,
    inout         FIXED_IO_ddr_vrp,
    inout  [53:0] FIXED_IO_mio,
    inout         FIXED_IO_ps_clk,
    inout         FIXED_IO_ps_porb,
    inout         FIXED_IO_ps_srstb,
    // board I/O
    input  [1:0]  KEY,
    input  [7:0]  SW,
    output [7:0]  LEDR,
    inout         TM_CLK,
    inout         TM_DIO,
    input         UART_rxd,
    output        UART_txd,
    input         CLOCK_50,
    output [2:0]  TMDS_DATA_p,
    output [2:0]  TMDS_DATA_n,
    output [1:0]  TMDS_CLK_p,          // [0] = N22 (board <= V1.2), [1] = N19 (V1.3)
    output [1:0]  TMDS_CLK_n
);
    // ---------------------------------------------------------------- HDMI clocks
    // 50 MHz -> VCO 1000 MHz -> 25 MHz pixel clock (640x480@60) and 125 MHz (5 x, DDR serializer)
    wire clk_fb, clk_pix_mmcm, clk_ser_mmcm, mmcm_locked, pix_clk, ser_clk;
    MMCME2_BASE #(
        .CLKIN1_PERIOD(20.0), .CLKFBOUT_MULT_F(20.0),
        .CLKOUT0_DIVIDE_F(40.0), .CLKOUT1_DIVIDE(8), .DIVCLK_DIVIDE(1)
    ) u_mmcm (
        .CLKIN1(CLOCK_50), .CLKFBIN(clk_fb), .CLKFBOUT(clk_fb),
        .CLKOUT0(clk_pix_mmcm), .CLKOUT1(clk_ser_mmcm),
        .CLKOUT0B(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB(),
        .LOCKED(mmcm_locked), .PWRDWN(1'b0), .RST(1'b0)
    );
    BUFG u_bufg_pix (.I(clk_pix_mmcm), .O(pix_clk));
    BUFG u_bufg_ser (.I(clk_ser_mmcm), .O(ser_clk));
    reg [3:0] vrst = 4'hF;
    always @(posedge pix_clk or negedge mmcm_locked)
        if (!mmcm_locked) vrst <= 4'hF;
        else              vrst <= {vrst[2:0], 1'b0};

    wire [7:0] vid_r, vid_g, vid_b;
    wire       vid_hs, vid_vs, vid_de;
    wire        clk_100;
    wire [9:0]  ledr;
    wire [47:0] hex;

    video_system_bd_wrapper U0 (
        .DDR_addr(DDR_addr), .DDR_ba(DDR_ba), .DDR_cas_n(DDR_cas_n),
        .DDR_ck_n(DDR_ck_n), .DDR_ck_p(DDR_ck_p), .DDR_cke(DDR_cke),
        .DDR_cs_n(DDR_cs_n), .DDR_dm(DDR_dm), .DDR_dq(DDR_dq),
        .DDR_dqs_n(DDR_dqs_n), .DDR_dqs_p(DDR_dqs_p), .DDR_odt(DDR_odt),
        .DDR_ras_n(DDR_ras_n), .DDR_reset_n(DDR_reset_n), .DDR_we_n(DDR_we_n),
        .FIXED_IO_ddr_vrn(FIXED_IO_ddr_vrn), .FIXED_IO_ddr_vrp(FIXED_IO_ddr_vrp),
        .FIXED_IO_mio(FIXED_IO_mio), .FIXED_IO_ps_clk(FIXED_IO_ps_clk),
        .FIXED_IO_ps_porb(FIXED_IO_ps_porb), .FIXED_IO_ps_srstb(FIXED_IO_ps_srstb),
        .clk_100 (clk_100),
        .key_n   (KEY),
        .sw      (SW_ACTIVE_LOW ? ~SW : SW),
        .ledr    (ledr),
        .hex     (hex),
        .UART_0_rxd (UART_rxd),
        .UART_0_txd (UART_txd),
        .pix_clk    (pix_clk),
        .vid_r      (vid_r),
        .vid_g      (vid_g),
        .vid_b      (vid_b),
        .vid_hs     (vid_hs),
        .vid_vs     (vid_vs),
        .vid_de     (vid_de)
    );

    dvi_tx u_dvi (
        .pix_clk(pix_clk), .ser_clk(ser_clk), .rst(vrst[3]),
        .red(vid_r), .green(vid_g), .blue(vid_b),
        .hsync(vid_hs), .vsync(vid_vs), .de(vid_de),
        .tmds_data_p(TMDS_DATA_p), .tmds_data_n(TMDS_DATA_n),
        .tmds_clk_p(TMDS_CLK_p), .tmds_clk_n(TMDS_CLK_n)
    );

    assign LEDR = ledr[7:0];

    // HEX3_HEX0 register bytes have the TM1637 segment order already
    // (bit k = segment k, 1 = on); HEX3 is the leftmost digit
    reg [3:0] por = 4'hF;                  // reset the display driver after configuration
    always @(posedge clk_100) por <= {por[2:0], 1'b0};

    wire clk_o, dio_o;
    tm1637 #(.CLK_HZ(100_000_000)) u_tm (
        .clk(clk_100), .rst(por[3]),
        .segs({hex[31:24], hex[23:16], hex[15:8], hex[7:0]}), .brightness(3'd7),
        .clk_o(clk_o), .dio_o(dio_o)
    );
    assign TM_CLK = clk_o ? 1'bz : 1'b0;   // open drain
    assign TM_DIO = dio_o ? 1'bz : 1'b0;
endmodule
