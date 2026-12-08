`timescale 1ns / 1ps
// 800x600@60 (40 MHz) virtual DE1-SoC panel:
//   HEX5..HEX0 seven-segment digits (top), LEDR9..LEDR0 (middle),
//   KEY9..KEY0 (bottom, each key under the LEDR with the same number).
// Inputs come from the AXI clock domain and are re-synchronised here.
module hdmi_panel (
    input  wire        pix_clk,
    input  wire [9:0]  ledr_a,
    input  wire [47:0] hex_a,
    input  wire [9:0]  key_a,
    output reg  [7:0]  red,
    output reg  [7:0]  green,
    output reg  [7:0]  blue,
    output reg         hsync,
    output reg         vsync,
    output reg         de
);

// ---------------------------------------------------------------- CDC
(* ASYNC_REG = "TRUE" *) reg [67:0] s0, s1;
always @(posedge pix_clk) begin
    s0 <= {key_a, hex_a, ledr_a};
    s1 <= s0;
end
wire [9:0]  ledr = s1[9:0];
wire [47:0] hex  = s1[57:10];
wire [9:0]  key  = s1[67:58];

// ---------------------------------------------------------------- timing
localparam H_ACT = 800, H_FP = 40, H_SYNC = 128, H_BP = 88;
localparam V_ACT = 600, V_FP = 1,  V_SYNC = 4,   V_BP = 23;
localparam H_TOT = H_ACT + H_FP + H_SYNC + H_BP;   // 1056
localparam V_TOT = V_ACT + V_FP + V_SYNC + V_BP;   // 628

reg [10:0] hc = 0;
reg [9:0]  vc = 0;
always @(posedge pix_clk) begin
    if (hc == H_TOT - 1) begin
        hc <= 0;
        vc <= (vc == V_TOT - 1) ? 10'd0 : vc + 1'b1;
    end else
        hc <= hc + 1'b1;
end

wire act = (hc < H_ACT) && (vc < V_ACT);
wire [10:0] x = hc;
wire [9:0]  y = vc;

// ---------------------------------------------------------------- seven-segment
// digit cell 80x140 at (40 + k*125, 70), k = 0 -> HEX5 ... k = 5 -> HEX0
localparam DX0 = 40, DY0 = 70, DPITCH = 125, DW = 80, DH = 140, T = 14;

function in_rect(input [10:0] px, input [9:0] py,
                 input [10:0] x0, input [9:0] y0, input [10:0] x1, input [9:0] y1);
    in_rect = (px >= x0) && (px < x1) && (py >= y0) && (py < y1);
endfunction

reg       seg_hit, seg_on;
reg [2:0] dk;
reg [10:0] lx;
reg [9:0]  ly;
reg [6:0]  segs;
integer ks, kc, kl, kk;
always @* begin
    seg_hit = 1'b0;
    seg_on  = 1'b0;
    dk = 0; lx = 0; ly = 0; segs = 0;
    for (ks = 0; ks < 6; ks = ks + 1) begin
        if (x >= DX0 + ks*DPITCH && x < DX0 + ks*DPITCH + DW && y >= DY0 && y < DY0 + DH) begin
            dk = 5 - ks;
            lx = x - (DX0 + ks*DPITCH);
            ly = y - DY0;
        end
    end
    if (y >= DY0 && y < DY0 + DH && lx < DW) begin
        segs = hex[dk*8 +: 7];
        if (x >= DX0 && x < DX0 + 5*DPITCH + DW) begin
            // a b c d e f g = bits 0..6
            if (in_rect(lx, ly, T, 0,          DW-T, T))          begin seg_hit = 1; seg_on = segs[0]; end
            if (in_rect(lx, ly, DW-T, T,       DW, DH/2))         begin seg_hit = 1; seg_on = segs[1]; end
            if (in_rect(lx, ly, DW-T, DH/2,    DW, DH-T))         begin seg_hit = 1; seg_on = segs[2]; end
            if (in_rect(lx, ly, T, DH-T,       DW-T, DH))         begin seg_hit = 1; seg_on = segs[3]; end
            if (in_rect(lx, ly, 0, DH/2,       T, DH-T))          begin seg_hit = 1; seg_on = segs[4]; end
            if (in_rect(lx, ly, 0, T,          T, DH/2))          begin seg_hit = 1; seg_on = segs[5]; end
            if (in_rect(lx, ly, T, DH/2-T/2,   DW-T, DH/2+T/2))   begin seg_hit = 1; seg_on = segs[6]; end
        end
    end
end

// digit cell border test (so digits are inside a visible cell)
reg in_digit_cell;
always @* begin
    in_digit_cell = 1'b0;
    for (kc = 0; kc < 6; kc = kc + 1)
        if (x >= DX0 + kc*DPITCH - 8 && x < DX0 + kc*DPITCH + DW + 8 && y >= DY0 - 8 && y < DY0 + DH + 8)
            in_digit_cell = 1'b1;
end

// ---------------------------------------------------------------- LEDR
// LEDR9 at left: box 50x50 at (40 + j*75, 300), j = 0 -> LEDR9
localparam LX0 = 40, LY0 = 300, LPITCH = 75, LW = 50;
reg led_hit, led_on;
always @* begin
    led_hit = 1'b0; led_on = 1'b0;
    for (kl = 0; kl < 10; kl = kl + 1)
        if (x >= LX0 + kl*LPITCH && x < LX0 + kl*LPITCH + LW && y >= LY0 && y < LY0 + LW) begin
            led_hit = 1'b1;
            led_on  = ledr[9 - kl];
        end
end

// ---------------------------------------------------------------- KEY
// KEY9 at left: 50x34 under each LEDR box, at (40 + j*75, 400), j = 0 -> KEY9
localparam KY0 = 400, KH = 34;
reg key_hit, key_on;
always @* begin
    key_hit = 1'b0; key_on = 1'b0;
    for (kk = 0; kk < 10; kk = kk + 1)
        if (x >= LX0 + kk*LPITCH && x < LX0 + kk*LPITCH + LW && y >= KY0 && y < KY0 + KH) begin
            key_hit = 1'b1;
            key_on  = key[9 - kk];
        end
end

// ---------------------------------------------------------------- colour
reg [23:0] rgb;
always @* begin
    rgb = 24'h1C2230;                                   // background
    if (y < 40)                rgb = 24'h0B3D6E;        // header bar
    if (in_digit_cell)         rgb = 24'h101010;
    if (seg_hit)               rgb = seg_on ? 24'hFF2A1A : 24'h3A1210;
    if (led_hit)               rgb = led_on ? 24'hFF3020 : 24'h402020;
    if (key_hit)               rgb = key_on ? 24'h40C0FF : 24'h505868;
end

always @(posedge pix_clk) begin
    de    <= act;
    hsync <= (hc >= H_ACT + H_FP) && (hc < H_ACT + H_FP + H_SYNC);   // positive
    vsync <= (vc >= V_ACT + V_FP) && (vc < V_ACT + V_FP + V_SYNC);   // positive
    {red, green, blue} <= act ? rgb : 24'h000000;
end

endmodule
