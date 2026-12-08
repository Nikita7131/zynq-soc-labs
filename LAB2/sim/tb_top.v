`timescale 1ns / 1ps
// Simulates the real top level (component_tutorial) with a stub for the
// MicroBlaze system that outputs to_hex = 0x1234579D (the value of tutorial
// step 25), and decodes the TM1637 bus: START/STOP, bytes LSB first, ACK clock.
// Expected for DIGITS = 4: 40 | C0 66 6D 07 6F ... no: digits are
// HEX3..HEX0 = 5 7 9 d -> 6D 07 6F 5E, then 8F.
module embedded_system_wrapper (input clk_50, input reset_n,
                                input [7:0] switches, output [31:0] to_hex);
    assign to_hex = 32'h1234579D;
endmodule

module tb_top;
    reg clk = 0, key = 0;
    always #10 clk = ~clk;                       // 50 MHz
    wire TM_CLK, TM_DIO;
    pullup (TM_CLK);
    pullup (TM_DIO);
    wire [7:0] ledr;

    component_tutorial #(.DIGITS(`DIGITS)) dut (
        .CLOCK_50(clk), .KEY(key), .SW(8'hFF), .LEDR(ledr),
        .TM_CLK(TM_CLK), .TM_DIO(TM_DIO));

    // ---- bus decoder
    reg [7:0] sh; integer nbit = 0, nbyte = 0; reg [8*64-1:0] line;
    reg [7:0] bytes [0:15]; integer frames = 0, i;
    always @(negedge TM_DIO) if (TM_CLK === 1'b1) begin nbit = 0; nbyte = 0; end      // START
    always @(posedge TM_CLK) begin
        if (nbit < 8) sh = {TM_DIO === 1'b1 ? 1'b1 : 1'b0, sh[7:1]};
        nbit = nbit + 1;
        if (nbit == 9) begin bytes[nbyte] = sh; nbyte = nbyte + 1; nbit = 0; end
    end
    always @(posedge TM_DIO) if (TM_CLK === 1'b1 && nbyte > 0) begin                   // STOP
        $write("transfer:");
        for (i = 0; i < nbyte; i = i + 1) $write(" %02X", bytes[i]);
        $write("\n");
        if (bytes[0][7:6] == 2'b10) frames = frames + 1;                              // 0x8x ends a frame
    end

    initial begin
        #1000 key = 1;                           // release reset
        wait (frames == 2);
        $display("LEDR = %02X (expected 9D)", ledr);
        $finish;
    end
    initial begin #40_000_000 $display("TIMEOUT"); $finish; end
endmodule
