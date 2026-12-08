`timescale 1ns / 1ps
// GMII RX filter between gmii_to_rgmii and the PS GEM (EMIO).
//
// At 10/100 Mb/s the GMII-to-RGMII core decodes RX_ER as (RX_CTL rise XOR
// RX_CTL fall). On this board the RTL8211E data changes between the two
// samples, so RX_ER glitches for one cycle at each RX_DV edge. The glitch on
// the last RX_DV cycle makes the GEM drop every frame as a symbol error.
// RX is delayed by one cycle and RX_ER is only passed while RX_DV is high on
// both neighbouring cycles; mid-frame errors still reach the GEM and the FCS
// check is untouched.
module gmii_rx_fix (
    input  wire       gmii_rx_clk,
    input  wire [7:0] in_rxd,
    input  wire       in_rx_dv,
    input  wire       in_rx_er,
    output reg  [7:0] out_rxd,
    output reg        out_rx_dv,
    output wire       out_rx_er
);

reg er_d = 1'b0;
reg dv_dd = 1'b0;

always @(posedge gmii_rx_clk) begin
    out_rxd   <= in_rxd;
    out_rx_dv <= in_rx_dv;
    er_d      <= in_rx_er;
    dv_dd     <= out_rx_dv;
end

assign out_rx_er = er_d & out_rx_dv & dv_dd & in_rx_dv;

endmodule
