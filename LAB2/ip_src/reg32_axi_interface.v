// AXI4-Lite slave interface for reg32 - the MicroBlaze/AXI counterpart of
// reg32_avalon_interface from the tutorial.
//   Avalon-MM              AXI4-Lite
//   chipselect & write     AWVALID & WVALID (one write channel handshake)
//   writedata              WDATA
//   byteenable             WSTRB
//   read / readdata        ARVALID / RDATA
//   Q_export (conduit)     Q_export (plain port, exported from the block design)
// One register: every address in the slave's range maps to it, as on Avalon.
// Port names follow the s_axi_* convention so IP Packager infers the AXI
// interface, its clock and its reset by itself.
module reg32_axi_interface #(
    parameter C_S_AXI_ADDR_WIDTH = 4
)(
    input  wire                          s_axi_aclk,
    input  wire                          s_axi_aresetn,
    // write address / data / response
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_awaddr,
    input  wire [2:0]                    s_axi_awprot,
    input  wire                          s_axi_awvalid,
    output wire                          s_axi_awready,
    input  wire [31:0]                   s_axi_wdata,
    input  wire [3:0]                    s_axi_wstrb,
    input  wire                          s_axi_wvalid,
    output wire                          s_axi_wready,
    output wire [1:0]                    s_axi_bresp,
    output reg                           s_axi_bvalid,
    input  wire                          s_axi_bready,
    // read address / data
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_araddr,
    input  wire [2:0]                    s_axi_arprot,
    input  wire                          s_axi_arvalid,
    output wire                          s_axi_arready,
    output reg  [31:0]                   s_axi_rdata,
    output wire [1:0]                    s_axi_rresp,
    output reg                           s_axi_rvalid,
    input  wire                          s_axi_rready,
    // signal for exporting register contents outside of the embedded system
    output wire [31:0]                   Q_export
);
    wire [31:0] from_reg;

    // Write: take address and data together, then answer with BVALID
    wire write = s_axi_awvalid & s_axi_wvalid & ~s_axi_bvalid;
    assign s_axi_awready = write;
    assign s_axi_wready  = write;
    assign s_axi_bresp   = 2'b00;                      // OKAY
    always @(posedge s_axi_aclk)
        if (!s_axi_aresetn)                 s_axi_bvalid <= 1'b0;
        else if (write)                     s_axi_bvalid <= 1'b1;
        else if (s_axi_bready)              s_axi_bvalid <= 1'b0;

    // local_byteenable = (chipselect & write) ? byteenable : 4'd0
    wire [3:0] local_byteenable = write ? s_axi_wstrb : 4'd0;

    reg32 U1 (.clock(s_axi_aclk), .resetn(s_axi_aresetn), .D(s_axi_wdata),
              .byteenable(local_byteenable), .Q(from_reg));

    // Read: readdata = from_reg
    assign s_axi_arready = s_axi_arvalid & ~s_axi_rvalid;
    assign s_axi_rresp   = 2'b00;
    always @(posedge s_axi_aclk)
        if (!s_axi_aresetn)                 s_axi_rvalid <= 1'b0;
        else if (s_axi_arready) begin       s_axi_rvalid <= 1'b1; s_axi_rdata <= from_reg; end
        else if (s_axi_rready)              s_axi_rvalid <= 1'b0;

    assign Q_export = from_reg;
endmodule
