`timescale 1ns / 1ps
// video_sys.v - the video part of the Lab 6 system (counterpart of Video_In_Subsystem,
// the edge detection of the DE1-SoC Computer and VGA_Subsystem).
//
//   ARM -> AXI4-Lite -> video in (pixels of the "camera", RGB565, 2 per word)
//                    -> edge detection (Sobel, 3x3, on the brightness)     [switchable]
//                    -> pixel buffer 320 x 240 x 16 bit (block RAM)
//   pixel buffer -> 640 x 480 @ 60 Hz (every pixel shown 2 x 2) -> gray / negative -> HDMI
//
// Registers (byte offsets, the DE1-SoC offsets where there is a counterpart):
//   0x030  HDMI control      bit0 gray, bit1 negative (part 2 of the lab, here by ARM)
//   0x060  Video-In buffer   (read) address of the pixel buffer = base + 0x40000
//   0x068  Video-In resolution (read) 240 << 16 | 320
//   0x06C  Video-In control  bit2 EN: 1 = new frames are written, 0 = picture (frozen)
//   0x070  Edge detection    bit0 = on
//   0x074  Edge settings     [7:0] threshold (0 = gray edges), [11:8] gain (x/4, 0 -> 4)
//   0x100  Video-In data     (write) {pixel(x+1), pixel(x)}, RGB565, in raster order
//   0x104  Video-In frame    (write) start of a new frame (x = y = 0)
//   0x108  Video-In counters (read) [31:16] frames received, [15:0] lines of the frame
//   0x170  ID                (read) 0x56494445 "VIDE"
//   0x40000..0x7FFFF  pixel buffer (read), one word = 2 pixels {x+1, x}
module video_sys #(
    parameter W = 320,
    parameter H = 240
)(
    // AXI4-Lite slave
    input  wire        s_axi_aclk,
    input  wire        s_axi_aresetn,
    input  wire [18:0] s_axi_awaddr,
    input  wire [2:0]  s_axi_awprot,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [18:0] s_axi_araddr,
    input  wire [2:0]  s_axi_arprot,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,
    // video output (pixel clock 25 MHz)
    input  wire        pix_clk,
    output reg  [7:0]  vid_r,
    output reg  [7:0]  vid_g,
    output reg  [7:0]  vid_b,
    output reg         vid_hs,
    output reg         vid_vs,
    output reg         vid_de
);
    localparam N = W * H;
    wire clk = s_axi_aclk;
    wire rst = ~s_axi_aresetn;

    // ------------------------------------------------------------ registers
    reg        in_en   = 1'b1;
    reg        edge_on = 1'b0;
    reg [7:0]  thr     = 8'd0;
    reg [3:0]  gain    = 4'd4;
    reg [1:0]  hdmi_mode = 2'd0;
    reg [15:0] frames  = 16'd0;

    // ------------------------------------------------------------ pixel buffer
    // port A (100 MHz): written by the pixel engine or read by AXI (never at the same
    // time: a write is not taken during a read and the other way round);
    // port B (25 MHz): read by the HDMI output
    reg        fb_we;
    reg [16:0] fb_wa;
    reg [15:0] fb_wd;
    reg [16:0] fb_ra;
    wire [15:0] fb_rd;
    wire [16:0] fb_a = fb_we ? fb_wa : fb_ra;
    reg  [16:0] va;            // HDMI read address
    wire [15:0] vd;
    xpm_memory_tdpram #(
        .MEMORY_SIZE(N * 16), .MEMORY_PRIMITIVE("block"), .CLOCKING_MODE("independent_clock"),
        .ADDR_WIDTH_A(17), .ADDR_WIDTH_B(17), .WRITE_DATA_WIDTH_A(16), .WRITE_DATA_WIDTH_B(16),
        .READ_DATA_WIDTH_A(16), .READ_DATA_WIDTH_B(16), .BYTE_WRITE_WIDTH_A(16), .BYTE_WRITE_WIDTH_B(16),
        .READ_LATENCY_A(1), .READ_LATENCY_B(1), .WRITE_MODE_A("read_first"), .WRITE_MODE_B("read_first"),
        .MEMORY_INIT_PARAM("0"), .USE_MEM_INIT(0)
    ) u_fb (
        .clka(clk), .rsta(1'b0), .ena(1'b1), .regcea(1'b1), .wea(fb_we), .addra(fb_a), .dina(fb_wd), .douta(fb_rd),
        .clkb(pix_clk), .rstb(1'b0), .enb(1'b1), .regceb(1'b1), .web(1'b0), .addrb(va), .dinb(16'd0), .doutb(vd),
        .sleep(1'b0), .injectsbiterra(1'b0), .injectdbiterra(1'b0), .injectsbiterrb(1'b0), .injectdbiterrb(1'b0),
        .sbiterra(), .dbiterra(), .sbiterrb(), .dbiterrb()
    );

    // ------------------------------------------------------------ AXI write
    // a write is taken when the pixel engine is idle; a data word takes 4 cycles
    reg  busy;
    reg  rd_pend;
    wire wr = s_axi_awvalid & s_axi_wvalid & ~s_axi_bvalid & ~busy & ~rd_pend;
    assign s_axi_awready = wr;
    assign s_axi_wready  = wr;
    assign s_axi_bresp   = 2'b00;
    always @(posedge clk)
        if (rst)               s_axi_bvalid <= 1'b0;
        else if (wr)           s_axi_bvalid <= 1'b1;
        else if (s_axi_bready) s_axi_bvalid <= 1'b0;

    // ------------------------------------------------------------ video in + edge detection
    reg  [8:0]  x;            // position of the incoming pixel
    reg  [7:0]  y;
    reg  [31:0] pair;         // the two pixels of the word
    reg  [2:0]  st;           // 0 idle, 1 brightness + line buffers, 2 Sobel, 3 write, 4 border
    reg         second;       // 0: low pixel of the word, 1: high pixel
    reg  [16:0] baddr;        // border pixel to blacken in step 4
    reg  [7:0]  lb1 [0:W-1];  // brightness of the previous line
    reg  [7:0]  lb2 [0:W-1];  // and of the line before it
    reg  [7:0]  up1, up2;     // lb1[x], lb2[x]
    reg  [7:0]  lum_r;        // brightness of the pixel
    reg  [15:0] px_r;
    reg  [11:0] sum_r;        // |Gx| + |Gy|
    reg  [7:0]  t0, m0, b0, t1, m1, b1;   // window columns x-1 (0) and x-2 (1)

    wire [15:0] px  = second ? pair[31:16] : pair[15:0];
    wire [7:0]  r8  = {px[15:11], px[15:13]};
    wire [7:0]  g8  = {px[10:5],  px[10:9]};
    wire [7:0]  b8  = {px[4:0],   px[4:2]};
    wire [15:0] ysum = r8 * 8'd77 + g8 * 8'd150 + b8 * 8'd29;

    // step 2: Sobel 3x3 centred on (x-1, y-1): columns x (up2, up1, lum_r), x-1 (t0, m0, b0), x-2 (t1, m1, b1)
    wire signed [11:0] gx = ($signed({4'd0, up2}) + 2 * $signed({4'd0, up1}) + $signed({4'd0, lum_r}))
                          - ($signed({4'd0, t1})  + 2 * $signed({4'd0, m1})  + $signed({4'd0, b1}));
    wire signed [11:0] gy = ($signed({4'd0, b1})  + 2 * $signed({4'd0, b0})  + $signed({4'd0, lum_r}))
                          - ($signed({4'd0, t1})  + 2 * $signed({4'd0, t0})  + $signed({4'd0, up2}));
    wire [11:0] ax  = gx[11] ? -gx : gx;
    wire [11:0] ay  = gy[11] ? -gy : gy;
    // step 3: gain and threshold
    wire [16:0] mag = sum_r * (gain == 0 ? 4'd4 : gain);
    wire [14:0] mg  = mag[16:2];
    wire [7:0]  e8  = (mg > 255) ? 8'd255 : mg[7:0];
    wire [7:0]  e   = (thr == 0) ? e8 : ((e8 > thr) ? 8'd255 : 8'd0);
    wire [15:0] edge_px = {e[7:3], e[7:2], e[7:3]};
    wire        border  = (x == 0) || (y == 0) || (x == W - 1) || (y == H - 1);
    wire [16:0] addr_xy = {y, 8'd0} + {y, 6'd0} + x;                 // y * 320 + x
    wire [16:0] addr_c  = addr_xy - W - 1;                           // (x-1, y-1)

    always @(posedge clk) begin
        fb_we <= 1'b0;
        if (rst) begin
            busy <= 1'b0; st <= 3'd0; x <= 0; y <= 0;
            in_en <= 1'b1; edge_on <= 1'b0; thr <= 0; gain <= 4'd4; hdmi_mode <= 0; frames <= 0;
        end else begin
            if (wr) begin
                case (s_axi_awaddr[11:0])
                    12'h030: hdmi_mode <= s_axi_wdata[1:0];
                    12'h06C: in_en     <= s_axi_wdata[2];
                    12'h070: edge_on   <= s_axi_wdata[0];
                    12'h074: begin thr <= s_axi_wdata[7:0]; gain <= s_axi_wdata[11:8]; end
                    12'h104: begin x <= 0; y <= 0; frames <= frames + 1'b1; end
                    12'h100: if (in_en) begin pair <= s_axi_wdata; second <= 1'b0; st <= 3'd1; busy <= 1'b1; end
                    default: ;
                endcase
            end
            case (st)
                3'd1: begin                       // brightness, line buffers at x
                    up1   <= lb1[x];
                    up2   <= lb2[x];
                    lum_r <= ysum[15:8];
                    px_r  <= px;
                    st    <= 3'd2;
                end
                3'd2: begin                       // Sobel, shift the window
                    sum_r <= ax + ay;
                    lb1[x] <= lum_r;
                    lb2[x] <= up1;
                    {t1, m1, b1} <= {t0, m0, b0};
                    {t0, m0, b0} <= {up2, up1, lum_r};
                    st <= 3'd3;
                end
                3'd3: begin                       // write the pixel, next position
                    if (!edge_on) begin
                        fb_we <= 1'b1; fb_wa <= addr_xy; fb_wd <= px_r;
                    end else if (x >= 2 && y >= 2) begin
                        fb_we <= 1'b1; fb_wa <= addr_c; fb_wd <= edge_px;
                    end
                    baddr <= addr_xy;
                    if (x == W - 1) begin
                        x <= 0;
                        y <= (y == H - 1) ? 8'd0 : y + 1'b1;
                    end else
                        x <= x + 1'b1;
                    if (edge_on && border)  st <= 3'd4;
                    else if (second)        begin st <= 3'd0; busy <= 1'b0; end
                    else                    begin second <= 1'b1; st <= 3'd1; end
                end
                3'd4: begin                       // black border pixel (edge mode)
                    fb_we <= 1'b1; fb_wa <= baddr; fb_wd <= 16'h0000;
                    if (second) begin st <= 3'd0; busy <= 1'b0; end
                    else        begin second <= 1'b1; st <= 3'd1; end
                end
                default: ;
            endcase
        end
    end

    // ------------------------------------------------------------ AXI read
    reg [18:0] rd_addr;
    assign s_axi_arready = s_axi_arvalid & ~s_axi_rvalid & ~rd_pend & ~busy & ~wr & ~fb_we;
    assign s_axi_rresp   = 2'b00;
    reg [1:0]  rd_st;
    reg [15:0] rd_lo;
    always @(posedge clk) begin
        if (rst) begin
            s_axi_rvalid <= 1'b0; rd_pend <= 1'b0; rd_st <= 0;
        end else begin
            if (s_axi_arready) begin
                rd_pend <= 1'b1; rd_addr <= s_axi_araddr; rd_st <= 0;
                fb_ra <= {s_axi_araddr[17:2], 1'b0};
            end else if (rd_pend) begin
                if (!rd_addr[18]) begin
                    case (rd_addr[11:0])
                        12'h030: s_axi_rdata <= {30'd0, hdmi_mode};
                        12'h060: s_axi_rdata <= 32'h43CC0000;
                        12'h068: s_axi_rdata <= {16'd240, 16'd320};
                        12'h06C: s_axi_rdata <= {29'd0, in_en, 2'b00};
                        12'h070: s_axi_rdata <= {31'd0, edge_on};
                        12'h074: s_axi_rdata <= {20'd0, gain, thr};
                        12'h108: s_axi_rdata <= {frames, 8'd0, y};
                        12'h170: s_axi_rdata <= 32'h56494445;
                        default: s_axi_rdata <= 32'd0;
                    endcase
                    s_axi_rvalid <= 1'b1; rd_pend <= 1'b0;
                end else begin                  // pixel buffer: two reads, 2 cycles each
                    rd_st <= rd_st + 1'b1;
                    case (rd_st)
                        2'd1: begin rd_lo <= fb_rd; fb_ra <= fb_ra + 1'b1; end
                        2'd3: begin s_axi_rdata <= {fb_rd, rd_lo}; s_axi_rvalid <= 1'b1; rd_pend <= 1'b0; end
                        default: ;
                    endcase
                end
            end else if (s_axi_rready)
                s_axi_rvalid <= 1'b0;
        end
    end

    // ------------------------------------------------------------ HDMI 640x480@60
    // the pixel buffer is read through its port B (u_fb above) on the pixel clock

    reg [9:0] hc = 0, vc = 0;
    always @(posedge pix_clk) begin
        if (hc == 799) begin hc <= 0; vc <= (vc == 524) ? 10'd0 : vc + 1'b1; end
        else hc <= hc + 1'b1;
    end
    wire de0 = (hc < 640) && (vc < 480);
    wire hs0 = ~(hc >= 656 && hc < 752);
    wire vs0 = ~(vc >= 490 && vc < 492);
    reg  de1, de2, hs1, hs2, vs1, vs2;
    reg  [1:0] mode_s1, mode_s2;
    always @(posedge pix_clk) begin
        va <= vc[9:1] * W + hc[9:1];
        {de1, hs1, vs1} <= {de0, hs0, vs0};
        {de2, hs2, vs2} <= {de1, hs1, vs1};
        mode_s1 <= hdmi_mode; mode_s2 <= mode_s1;
    end
    wire [7:0] R = {vd[15:11], vd[15:13]};
    wire [7:0] G = {vd[10:5],  vd[10:9]};
    wire [7:0] B = {vd[4:0],   vd[4:2]};
    wire [15:0] yy = R * 8'd77 + G * 8'd150 + B * 8'd29;
    wire [7:0] Y = yy[15:8];
    wire [7:0] R1 = mode_s2[0] ? Y : R;
    wire [7:0] G1 = mode_s2[0] ? Y : G;
    wire [7:0] B1 = mode_s2[0] ? Y : B;
    always @(posedge pix_clk) begin
        vid_de <= de2; vid_hs <= hs2; vid_vs <= vs2;
        vid_r  <= de2 ? (mode_s2[1] ? ~R1 : R1) : 8'd0;
        vid_g  <= de2 ? (mode_s2[1] ? ~G1 : G1) : 8'd0;
        vid_b  <= de2 ? (mode_s2[1] ? ~B1 : B1) : 8'd0;
    end
endmodule
