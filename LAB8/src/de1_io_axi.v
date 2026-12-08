`timescale 1ns / 1ps
// DE1-SoC-Computer-like peripheral block on AXI4-Lite (PS M_AXI_GP0).
// Register offsets match the DE1-SoC lightweight-bridge map, so lab code ports
// with only the base address changed (0xFF200000 -> 0x43C00000):
//   0x00 LEDR        data [9:0]                       RW
//   0x20 HEX3_HEX0   [6:0]=HEX0 [14:8]=HEX1 ...       RW  (1 = segment on)
//   0x30 HEX5_HEX4   [6:0]=HEX4 [14:8]=HEX5           RW
//   0x40 SW          data [7:0]  butt8..butt1, 1 = pressed  RO
//   0x50 KEY         data [9:0]  1 = pressed          RO
//   0x58 KEY         interruptmask [9:0]              RW
//   0x5C KEY         edgecapture [9:0], write 1 clr   RW1C
//   0x60 KEY_VIRT    [9:0] software-pressed keys      RW
//   0x70 ID          0xDE10C0DE                       RO
// Lab 8: FPGA Timer0 (Altera/Intel Interval Timer) at +0x2000, as at 0xFF202000 on DE1-SoC,
// 16-bit registers in 32-bit words, counted at s_axi_aclk = 100 MHz:
//   0x2000 status   bit0 TO (write anything: clear), bit1 RUN
//   0x2004 control  bit0 ITO, bit1 CONT, bit2 START, bit3 STOP
//   0x2008 periodl  0x200C periodh   (writing a period stops the timer and loads the counter)
//   0x2010 snapl    0x2014 snaph     (write: capture the counter)
// irq_timer = TO & ITO -> PS IRQ_F2P[1] (GIC ID 62)
// KEY[i] = physical button i (i = 0,1: K21, J20; debounced) OR KEY_VIRT[i].
// SW = the 8 buttons of the expansion board (no slide switches on Smart ZYNQ SP).
// irq = |(edgecapture & interruptmask)  -> PS IRQ_F2P
module de1_io_axi #(
    parameter integer DEBOUNCE_CYCLES = 1000000      // 10 ms at 100 MHz
)(
    input  wire        s_axi_aclk,
    input  wire        s_axi_aresetn,
    input  wire [15:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output reg         s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output reg         s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [15:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output reg         s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,

    input  wire [1:0]  key_n,          // raw board buttons, active low
    input  wire [7:0]  sw,             // butt8..butt1, 1 = pressed
    output reg  [9:0]  ledr,
    output reg  [47:0] hex,            // {HEX5..HEX0} x 8 bits, [6:0] used
    output wire [9:0]  key_state,      // KEY9..KEY0, 1 = pressed
    output wire        irq,
    output wire        irq_timer
);

assign s_axi_bresp = 2'b00;
assign s_axi_rresp = 2'b00;

// ---------------------------------------------------------------- board buttons
reg [1:0] k_s0 = 2'b11, k_s1 = 2'b11;
always @(posedge s_axi_aclk) begin
    k_s0 <= key_n;
    k_s1 <= k_s0;
end

reg [1:0]  phys_db = 2'b00;            // debounced, 1 = pressed
reg [19:0] db_cnt0 = 0, db_cnt1 = 0;
always @(posedge s_axi_aclk) begin
    if (~k_s1[0] == phys_db[0])                  db_cnt0 <= 0;
    else if (db_cnt0 == DEBOUNCE_CYCLES - 1) begin db_cnt0 <= 0; phys_db[0] <= ~k_s1[0]; end
    else                                         db_cnt0 <= db_cnt0 + 1'b1;
    if (~k_s1[1] == phys_db[1])                  db_cnt1 <= 0;
    else if (db_cnt1 == DEBOUNCE_CYCLES - 1) begin db_cnt1 <= 0; phys_db[1] <= ~k_s1[1]; end
    else                                         db_cnt1 <= db_cnt1 + 1'b1;
end

reg [7:0] sw_s0 = 8'd0, sw_s1 = 8'd0;
always @(posedge s_axi_aclk) begin
    sw_s0 <= sw;
    sw_s1 <= sw_s0;
end

reg  [9:0] key_virt = 10'd0;
wire [9:0] keys = {8'd0, phys_db} | key_virt;
reg  [9:0] keys_d = 10'd0;
always @(posedge s_axi_aclk) keys_d <= keys;
wire [9:0] key_press = keys & ~keys_d;
assign key_state = keys;

// ---------------------------------------------------------------- interval timer (Lab 8)
reg [31:0] t_period, t_count, t_snap;
reg        t_to, t_run, t_ito, t_cont;
assign irq_timer = t_to & t_ito;

// ---------------------------------------------------------------- registers
reg [9:0] key_mask;
reg [9:0] key_edge;
assign irq = |(key_edge & key_mask);

reg [15:0] wr_addr;
reg        aw_got, w_got;
reg [31:0] wr_data;

wire do_write = aw_got && w_got && !s_axi_bvalid;

always @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
        s_axi_awready <= 1'b0;
        s_axi_wready  <= 1'b0;
        s_axi_bvalid  <= 1'b0;
        aw_got <= 1'b0;
        w_got  <= 1'b0;
        ledr <= 10'd0;
        hex  <= 48'd0;
        key_mask <= 10'd0;
        key_edge <= 10'd0;
        key_virt <= 10'd0;
        t_period <= 32'd0; t_count <= 32'd0; t_snap <= 32'd0;
        t_to <= 1'b0; t_run <= 1'b0; t_ito <= 1'b0; t_cont <= 1'b0;
    end else begin
        s_axi_awready <= 1'b0;
        s_axi_wready  <= 1'b0;
        if (s_axi_awvalid && !aw_got && !s_axi_awready) begin
            s_axi_awready <= 1'b1;
            wr_addr <= s_axi_awaddr;
            aw_got  <= 1'b1;
        end
        if (s_axi_wvalid && !w_got && !s_axi_wready) begin
            s_axi_wready <= 1'b1;
            wr_data <= s_axi_wdata;
            w_got   <= 1'b1;
        end

        key_edge <= key_edge | key_press;

        // timer: counts down to 0, then TO; reload with the period (CONT: keep running)
        if (t_run) begin
            if (t_count == 32'd0) begin
                t_to    <= 1'b1;
                t_count <= t_period;
                if (!t_cont) t_run <= 1'b0;
            end else
                t_count <= t_count - 1'b1;
        end

        if (do_write) begin
            aw_got <= 1'b0;
            w_got  <= 1'b0;
            s_axi_bvalid <= 1'b1;
            if (wr_addr[15:8] == 8'h20) case (wr_addr[7:0])
                8'h00: t_to <= 1'b0;
                8'h04: begin
                    t_ito  <= wr_data[0];
                    t_cont <= wr_data[1];
                    if (wr_data[2]) t_run <= 1'b1;
                    if (wr_data[3]) t_run <= 1'b0;
                end
                8'h08: begin t_period[15:0]  <= wr_data[15:0]; t_count <= {t_period[31:16], wr_data[15:0]}; t_run <= 1'b0; end
                8'h0C: begin t_period[31:16] <= wr_data[15:0]; t_count <= {wr_data[15:0], t_period[15:0]}; t_run <= 1'b0; end
                8'h10, 8'h14: t_snap <= t_count;
                default: ;
            endcase
            else if (wr_addr[15:8] == 8'h00) case (wr_addr[7:0])
                8'h00: ledr <= wr_data[9:0];
                8'h20: hex[31:0]  <= {1'b0, wr_data[30:24], 1'b0, wr_data[22:16],
                                      1'b0, wr_data[14:8],  1'b0, wr_data[6:0]};
                8'h30: hex[47:32] <= {1'b0, wr_data[14:8], 1'b0, wr_data[6:0]};
                8'h58: key_mask <= wr_data[9:0];
                8'h5C: key_edge <= (key_edge | key_press) & ~wr_data[9:0];
                8'h60: key_virt <= wr_data[9:0];
                default: ;
            endcase
        end else if (s_axi_bvalid && s_axi_bready)
            s_axi_bvalid <= 1'b0;
    end
end

always @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
        s_axi_arready <= 1'b0;
        s_axi_rvalid  <= 1'b0;
        s_axi_rdata   <= 32'd0;
    end else begin
        s_axi_arready <= 1'b0;
        if (s_axi_arvalid && !s_axi_rvalid && !s_axi_arready) begin
            s_axi_arready <= 1'b1;
            s_axi_rvalid  <= 1'b1;
            if (s_axi_araddr[15:8] == 8'h20) case (s_axi_araddr[7:0])
                8'h00: s_axi_rdata <= {30'd0, t_run, t_to};
                8'h04: s_axi_rdata <= {28'd0, 1'b0, 1'b0, t_cont, t_ito};
                8'h08: s_axi_rdata <= {16'd0, t_period[15:0]};
                8'h0C: s_axi_rdata <= {16'd0, t_period[31:16]};
                8'h10: s_axi_rdata <= {16'd0, t_snap[15:0]};
                8'h14: s_axi_rdata <= {16'd0, t_snap[31:16]};
                default: s_axi_rdata <= 32'd0;
            endcase
            else if (s_axi_araddr[15:8] != 8'h00) s_axi_rdata <= 32'd0;
            else case (s_axi_araddr[7:0])
                8'h00: s_axi_rdata <= {22'd0, ledr};
                8'h20: s_axi_rdata <= hex[31:0];
                8'h30: s_axi_rdata <= {16'd0, hex[47:32]};
                8'h40: s_axi_rdata <= {24'd0, sw_s1};
                8'h50: s_axi_rdata <= {22'd0, keys};
                8'h58: s_axi_rdata <= {22'd0, key_mask};
                8'h5C: s_axi_rdata <= {22'd0, key_edge};
                8'h60: s_axi_rdata <= {22'd0, key_virt};
                8'h70: s_axi_rdata <= 32'hDE10C0DE;
                default: s_axi_rdata <= 32'd0;
            endcase
        end else if (s_axi_rvalid && s_axi_rready)
            s_axi_rvalid <= 1'b0;
    end
end

endmodule
