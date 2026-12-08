`timescale 1ns / 1ps
// tv_top.v - Lab 6, part 2: video system without a processor (the counterpart of the
// Terasic DE1_SoC_TV project: camera -> ITU-656 decoder -> YCbCr -> RGB -> VGA).
//
//   video source (in the PL)  ->  colour processing  ->  HDMI 640x480@60
//
// There is no camera input on Smart ZYNQ SP, so the "camera" is a video generator in the
// PL: colour bars, a grey ramp and a ball that moves every frame. The individual task:
//   butt1 (SW0) pressed  -> black-and-white picture (brightness Y = 0.30 R + 0.59 G + 0.11 B)
//   butt2 (SW1) pressed  -> negative picture (255 - colour)
//   both                 -> negative of the black-and-white picture
// LEDR0 / LEDR1 show the mode, the 4-digit indicator shows "COL", "bU" or "nEG".
module tv_top (
    input        CLOCK_50,
    input  [7:0] SW,                 // butt1..butt8, 0 = pressed
    input  [1:0] KEY,                // K21: reset of the video (0 = pressed)
    output [7:0] LEDR,
    inout        TM_CLK,
    inout        TM_DIO,
    output [2:0] TMDS_DATA_p,
    output [2:0] TMDS_DATA_n,
    output [1:0] TMDS_CLK_p,
    output [1:0] TMDS_CLK_n
);
    // ---------------------------------------------------------------- clocks
    wire clk_fb, clk_pix_mmcm, clk_ser_mmcm, locked, pix_clk, ser_clk;
    MMCME2_BASE #(
        .CLKIN1_PERIOD(20.0), .CLKFBOUT_MULT_F(20.0),
        .CLKOUT0_DIVIDE_F(40.0), .CLKOUT1_DIVIDE(8), .DIVCLK_DIVIDE(1)
    ) u_mmcm (
        .CLKIN1(CLOCK_50), .CLKFBIN(clk_fb), .CLKFBOUT(clk_fb),
        .CLKOUT0(clk_pix_mmcm), .CLKOUT1(clk_ser_mmcm),
        .CLKOUT0B(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB(),
        .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0)
    );
    BUFG u_b0 (.I(clk_pix_mmcm), .O(pix_clk));
    BUFG u_b1 (.I(clk_ser_mmcm), .O(ser_clk));
    reg [3:0] rst_p = 4'hF;
    always @(posedge pix_clk or negedge locked)
        if (!locked) rst_p <= 4'hF; else rst_p <= {rst_p[2:0], ~KEY[0]};
    wire rst = rst_p[3];

    // ---------------------------------------------------------------- buttons (sync)
    reg [1:0] m1, mode;
    always @(posedge pix_clk) begin m1 <= ~SW[1:0]; mode <= m1; end   // [0] gray, [1] negative

    // ---------------------------------------------------------------- timing 640x480@60
    reg [9:0] hc = 0, vc = 0;
    always @(posedge pix_clk)
        if (rst) begin hc <= 0; vc <= 0; end
        else if (hc == 799) begin hc <= 0; vc <= (vc == 524) ? 10'd0 : vc + 1'b1; end
        else hc <= hc + 1'b1;
    wire de = (hc < 640) && (vc < 480);
    wire hs = ~(hc >= 656 && hc < 752);
    wire vs = ~(vc >= 490 && vc < 492);

    // ---------------------------------------------------------------- video source
    reg [9:0] bx = 100, by = 300;          // ball position, moves 3/2 pixels per frame
    reg       dx = 1, dy = 0;
    always @(posedge pix_clk)
        if (hc == 0 && vc == 480) begin
            if (dx) bx <= (bx >= 600) ? bx : bx + 3; else bx <= (bx <= 40) ? bx : bx - 3;
            if (dy) by <= (by >= 440) ? by : by + 2; else by <= (by <= 280) ? by : by - 2;
            if (bx >= 600) dx <= 0; if (bx <= 40) dx <= 1;
            if (by >= 440) dy <= 0; if (by <= 280) dy <= 1;
        end
    wire [10:0] ddx = (hc > bx) ? hc - bx : bx - hc;
    wire [10:0] ddy = (vc > by) ? vc - by : by - vc;
    wire        ball = (ddx * ddx + ddy * ddy) < 40 * 40;
    reg  [7:0]  r0, g0, b0;
    always @(*) begin
        if (vc < 240) begin                // colour bars, 80 pixels each
            case (hc / 80)
                0: {r0, g0, b0} = 24'hFFFFFF;  1: {r0, g0, b0} = 24'hFFFF00;
                2: {r0, g0, b0} = 24'h00FFFF;  3: {r0, g0, b0} = 24'h00FF00;
                4: {r0, g0, b0} = 24'hFF00FF;  5: {r0, g0, b0} = 24'hFF0000;
                6: {r0, g0, b0} = 24'h0000FF;  default: {r0, g0, b0} = 24'h000000;
            endcase
        end else begin                     // grey ramp with a red-orange ball
            r0 = hc[9:2]; g0 = hc[9:2]; b0 = hc[9:2];
            if (ball) {r0, g0, b0} = 24'hFF4000;
        end
    end

    // ---------------------------------------------------------------- processing (individual task)
    reg  [7:0] r1, g1, b1;
    reg        de1, hs1, vs1;
    wire [15:0] y16 = r0 * 8'd77 + g0 * 8'd150 + b0 * 8'd29;
    always @(posedge pix_clk) begin
        {de1, hs1, vs1} <= {de, hs, vs};
        r1 <= mode[0] ? y16[15:8] : r0;
        g1 <= mode[0] ? y16[15:8] : g0;
        b1 <= mode[0] ? y16[15:8] : b0;
    end
    reg  [7:0] r2, g2, b2;
    reg        de2, hs2, vs2;
    always @(posedge pix_clk) begin
        {de2, hs2, vs2} <= {de1, hs1, vs1};
        r2 <= de1 ? (mode[1] ? ~r1 : r1) : 8'd0;
        g2 <= de1 ? (mode[1] ? ~g1 : g1) : 8'd0;
        b2 <= de1 ? (mode[1] ? ~b1 : b1) : 8'd0;
    end

    dvi_tx u_dvi (
        .pix_clk(pix_clk), .ser_clk(ser_clk), .rst(rst),
        .red(r2), .green(g2), .blue(b2), .hsync(hs2), .vsync(vs2), .de(de2),
        .tmds_data_p(TMDS_DATA_p), .tmds_data_n(TMDS_DATA_n),
        .tmds_clk_p(TMDS_CLK_p), .tmds_clk_n(TMDS_CLK_n)
    );

    // ---------------------------------------------------------------- LEDs and indicator
    assign LEDR = {6'd0, mode};
    // TM1637 bytes: bit k = segment k (a..g), digit 0 = left
    wire [31:0] text = (mode == 2'b00) ? 32'h39_3F_38_00 :      // "COL "
                       (mode == 2'b01) ? 32'h7C_3E_00_00 :      // "bU  " (bw)
                       (mode == 2'b10) ? 32'h54_79_3D_00 :      // "nEG "
                                         32'h54_79_3D_7C;       // "nEGb"
    wire clk_o, dio_o;
    tm1637 #(.CLK_HZ(25_000_000)) u_tm (
        .clk(pix_clk), .rst(rst), .segs(text), .brightness(3'd7), .clk_o(clk_o), .dio_o(dio_o)
    );
    assign TM_CLK = clk_o ? 1'bz : 1'b0;
    assign TM_DIO = dio_o ? 1'bz : 1'b0;
endmodule
