`timescale 1ns / 1ps
// Minimal DVI/HDMI transmitter for 7-series: TMDS 8b/10b encode + OSERDESE2 10:1.
// pix_clk = pixel clock, ser_clk = 5 x pix_clk (DDR -> 10 bits per pixel).
// The TMDS clock is driven on two pairs: Smart ZYNQ SP <= V1.2 uses N22,
// V1.3 moved it to N19 (same trick as the hellofpga demo).
module dvi_tx (
    input  wire       pix_clk,
    input  wire       ser_clk,
    input  wire       rst,
    input  wire [7:0] red,
    input  wire [7:0] green,
    input  wire [7:0] blue,
    input  wire       hsync,
    input  wire       vsync,
    input  wire       de,
    output wire [2:0] tmds_data_p,
    output wire [2:0] tmds_data_n,
    output wire [1:0] tmds_clk_p,
    output wire [1:0] tmds_clk_n
);

wire [9:0] enc [0:2];
tmds_encoder u_enc_b (.clk(pix_clk), .data(blue),  .c0(hsync), .c1(vsync), .de(de), .q_out(enc[0]));
tmds_encoder u_enc_g (.clk(pix_clk), .data(green), .c0(1'b0),  .c1(1'b0),  .de(de), .q_out(enc[1]));
tmds_encoder u_enc_r (.clk(pix_clk), .data(red),   .c0(1'b0),  .c1(1'b0),  .de(de), .q_out(enc[2]));

genvar ch;
generate
    for (ch = 0; ch < 3; ch = ch + 1) begin : g_data
        wire s;
        serializer_10to1 u_ser (.pix_clk(pix_clk), .ser_clk(ser_clk), .rst(rst), .data(enc[ch]), .out(s));
        OBUFDS #(.IOSTANDARD("TMDS_33")) u_obuf (.I(s), .O(tmds_data_p[ch]), .OB(tmds_data_n[ch]));
    end
    for (ch = 0; ch < 2; ch = ch + 1) begin : g_clk
        wire s;
        serializer_10to1 u_ser (.pix_clk(pix_clk), .ser_clk(ser_clk), .rst(rst), .data(10'b0000011111), .out(s));
        OBUFDS #(.IOSTANDARD("TMDS_33")) u_obuf (.I(s), .O(tmds_clk_p[ch]), .OB(tmds_clk_n[ch]));
    end
endgenerate

endmodule


// DVI 1.0 TMDS encoder (registered output)
module tmds_encoder (
    input  wire       clk,
    input  wire [7:0] data,
    input  wire       c0,
    input  wire       c1,
    input  wire       de,
    output reg  [9:0] q_out
);

function [3:0] ones8(input [7:0] v);
    ones8 = v[0] + v[1] + v[2] + v[3] + v[4] + v[5] + v[6] + v[7];
endfunction

wire [3:0] n1d = ones8(data);
wire use_xnor = (n1d > 4) || (n1d == 4 && data[0] == 1'b0);

wire [8:0] q_m;
assign q_m[0] = data[0];
genvar b;
generate
    for (b = 1; b < 8; b = b + 1) begin : g_qm
        assign q_m[b] = use_xnor ? ~(q_m[b-1] ^ data[b]) : (q_m[b-1] ^ data[b]);
    end
endgenerate
assign q_m[8] = ~use_xnor;

wire [3:0] n1q = ones8(q_m[7:0]);
wire [3:0] n0q = 4'd8 - n1q;

reg signed [4:0] cnt = 5'sd0;

always @(posedge clk) begin
    if (!de) begin
        cnt <= 5'sd0;
        case ({c1, c0})
            2'b00: q_out <= 10'b1101010100;
            2'b01: q_out <= 10'b0010101011;
            2'b10: q_out <= 10'b0101010100;
            default: q_out <= 10'b1010101011;
        endcase
    end else if (cnt == 0 || n1q == n0q) begin
        q_out <= {~q_m[8], q_m[8], q_m[8] ? q_m[7:0] : ~q_m[7:0]};
        if (q_m[8] == 1'b0)
            cnt <= cnt + $signed({1'b0, n0q}) - $signed({1'b0, n1q});
        else
            cnt <= cnt + $signed({1'b0, n1q}) - $signed({1'b0, n0q});
    end else if ((cnt > 0 && n1q > n0q) || (cnt < 0 && n0q > n1q)) begin
        q_out <= {1'b1, q_m[8], ~q_m[7:0]};
        cnt <= cnt + $signed({3'b0, q_m[8], 1'b0}) + $signed({1'b0, n0q}) - $signed({1'b0, n1q});
    end else begin
        q_out <= {1'b0, q_m[8], q_m[7:0]};
        cnt <= cnt - $signed({3'b0, ~q_m[8], 1'b0}) + $signed({1'b0, n1q}) - $signed({1'b0, n0q});
    end
end

endmodule


// 10:1 DDR serializer (OSERDESE2 master + slave), LSB first
module serializer_10to1 (
    input  wire       pix_clk,
    input  wire       ser_clk,
    input  wire       rst,
    input  wire [9:0] data,
    output wire       out
);

wire shift1, shift2;

OSERDESE2 #(
    .DATA_RATE_OQ("DDR"), .DATA_RATE_TQ("SDR"), .DATA_WIDTH(10),
    .SERDES_MODE("MASTER"), .TRISTATE_WIDTH(1), .TBYTE_CTL("FALSE"), .TBYTE_SRC("FALSE")
) u_master (
    .OQ(out), .OFB(), .TQ(), .TFB(), .SHIFTOUT1(), .SHIFTOUT2(), .TBYTEOUT(),
    .CLK(ser_clk), .CLKDIV(pix_clk),
    .D1(data[0]), .D2(data[1]), .D3(data[2]), .D4(data[3]),
    .D5(data[4]), .D6(data[5]), .D7(data[6]), .D8(data[7]),
    .OCE(1'b1), .RST(rst),
    .SHIFTIN1(shift1), .SHIFTIN2(shift2),
    .T1(1'b0), .T2(1'b0), .T3(1'b0), .T4(1'b0), .TBYTEIN(1'b0), .TCE(1'b0)
);

OSERDESE2 #(
    .DATA_RATE_OQ("DDR"), .DATA_RATE_TQ("SDR"), .DATA_WIDTH(10),
    .SERDES_MODE("SLAVE"), .TRISTATE_WIDTH(1), .TBYTE_CTL("FALSE"), .TBYTE_SRC("FALSE")
) u_slave (
    .OQ(), .OFB(), .TQ(), .TFB(), .SHIFTOUT1(shift1), .SHIFTOUT2(shift2), .TBYTEOUT(),
    .CLK(ser_clk), .CLKDIV(pix_clk),
    .D1(1'b0), .D2(1'b0), .D3(data[8]), .D4(data[9]),
    .D5(1'b0), .D6(1'b0), .D7(1'b0), .D8(1'b0),
    .OCE(1'b1), .RST(rst),
    .SHIFTIN1(1'b0), .SHIFTIN2(1'b0),
    .T1(1'b0), .T2(1'b0), .T3(1'b0), .T4(1'b0), .TBYTEIN(1'b0), .TCE(1'b0)
);

endmodule
