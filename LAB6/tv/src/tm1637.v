// Driver for a TM1637 4-digit seven-segment module (HW-069): keeps sending
//   [START 0x40 STOP] [START 0xC0 dig0 dig1 dig2 dig3 STOP] [START 0x88|bright STOP]
// i.e. "write data, auto-increment address", the four digits from address 0
// (leftmost), "display on". Bytes go LSB first; the 9th clock is the module's
// ACK, which is not checked. Segment byte: bit0 = a ... bit6 = g, bit7 = dp/colon.
// clk_o / dio_o: 1 = release the line (pull-up), 0 = pull low (open drain).
module tm1637 #(
    parameter CLK_HZ = 50_000_000,
    parameter BIT_HZ = 50_000               // bus bit rate (TM1637 allows up to ~250 kHz)
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] segs,                // {dig0 (left), dig1, dig2, dig3 (right)}
    input  wire [2:0]  brightness,          // 0..7
    output reg         clk_o,
    output reg         dio_o
);
    localparam integer DIV = CLK_HZ / (BIT_HZ * 4);    // 4 ticks per bit

    reg [15:0] div = 0;
    wire tick = (div == 0);
    always @(posedge clk)
        div <= (rst || tick) ? DIV - 1 : div - 1'b1;

    localparam S_START = 2'd0, S_BIT = 2'd1, S_STOP = 2'd2, S_GAP = 2'd3;
    reg [1:0]  st;
    reg [1:0]  ph;          // phase inside a START / bit / STOP symbol
    reg [2:0]  bi;          // byte number in the frame, 0..6
    reg [3:0]  k;           // bit number, 8 = ACK clock
    reg [31:0] frame;       // digits latched at the start of each frame
    reg [9:0]  gap;

    reg [7:0] cur;
    always @*
        case (bi)
            3'd0:    cur = 8'h40;                          // data command, auto increment
            3'd1:    cur = 8'hC0;                          // address 0
            3'd2:    cur = frame[31:24];
            3'd3:    cur = frame[23:16];
            3'd4:    cur = frame[15:8];
            3'd5:    cur = frame[7:0];
            default: cur = {5'b10001, brightness};         // display on
        endcase
    wire bitv       = (k == 4'd8) ? 1'b1 : cur[k[2:0]];   // release DIO for the ACK
    wire stop_after = (bi == 3'd0) || (bi == 3'd5) || (bi == 3'd6);

    always @(posedge clk)
        if (rst) begin
            st <= S_GAP; ph <= 0; bi <= 0; k <= 0; gap <= 0;
            clk_o <= 1'b1; dio_o <= 1'b1; frame <= 32'h0;
        end else if (tick) begin
            ph <= ph + 1'b1;
            case (st)
                S_START: case (ph)                         // DIO falls while CLK is high
                    2'd0: begin clk_o <= 1'b1; dio_o <= 1'b1; end
                    2'd1: dio_o <= 1'b0;
                    2'd2: clk_o <= 1'b0;
                    2'd3: begin st <= S_BIT; k <= 0; end
                endcase
                S_BIT: case (ph)                           // DIO changes while CLK is low
                    2'd0: clk_o <= 1'b0;
                    2'd1: dio_o <= bitv;
                    2'd2: clk_o <= 1'b1;
                    2'd3: if (k == 4'd8) begin
                              k <= 0;
                              if (stop_after) st <= S_STOP;
                              else            bi <= bi + 1'b1;
                          end else
                              k <= k + 1'b1;
                endcase
                S_STOP: case (ph)                          // DIO rises while CLK is high
                    2'd0: clk_o <= 1'b0;
                    2'd1: dio_o <= 1'b0;
                    2'd2: clk_o <= 1'b1;
                    2'd3: begin
                        dio_o <= 1'b1;
                        if (bi == 3'd6) begin st <= S_GAP; bi <= 0; gap <= 0; end
                        else begin st <= S_START; bi <= bi + 1'b1; end
                    end
                endcase
                S_GAP: begin                               // ~5 ms between frames
                    ph  <= 0;
                    gap <= gap + 1'b1;
                    if (&gap) begin st <= S_START; frame <= segs; end
                end
            endcase
        end
endmodule
