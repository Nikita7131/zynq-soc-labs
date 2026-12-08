`timescale 1ns / 1ps
// tb_timer.v - the interval timer of de1_io_axi (+0x2000): period 99 -> TO every 100 clocks,
// CONT + ITO -> irq_timer; status write clears TO; snapshot; STOP.
module tb_timer;
    reg clk = 0, rstn = 0;
    always #5 clk = ~clk;
    reg  [15:0] awaddr = 0, araddr = 0;
    reg  awvalid = 0, wvalid = 0, arvalid = 0;
    reg  [31:0] wdata = 0;
    wire awready, wready, bvalid, arready, rvalid;
    wire [31:0] rdata;
    wire irq, irq_timer;
    de1_io_axi #(.DEBOUNCE_CYCLES(4)) dut (
        .s_axi_aclk(clk), .s_axi_aresetn(rstn),
        .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(4'hF), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
        .s_axi_bresp(), .s_axi_bvalid(bvalid), .s_axi_bready(1'b1),
        .s_axi_araddr(araddr), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
        .s_axi_rdata(rdata), .s_axi_rresp(), .s_axi_rvalid(rvalid), .s_axi_rready(1'b1),
        .key_n(2'b11), .sw(8'd0), .ledr(), .hex(), .key_state(), .irq(irq), .irq_timer(irq_timer));
    task wr(input [15:0] a, input [31:0] d);
        begin
            @(posedge clk); awaddr <= a; wdata <= d; awvalid <= 1; wvalid <= 1;
            fork
                begin @(posedge clk iff awready); awvalid <= 0; end
                begin @(posedge clk iff wready);  wvalid  <= 0; end
            join
            @(posedge clk iff bvalid);
        end
    endtask
    reg [31:0] rv;
    task rd(input [15:0] a);
        begin
            @(posedge clk); araddr <= a; arvalid <= 1;
            @(posedge clk iff arready); arvalid <= 0;
            if (!rvalid) @(posedge clk iff rvalid);
            rv = rdata; @(posedge clk);
        end
    endtask
    integer t1, t2, errors = 0;
    initial begin
        repeat (5) @(posedge clk); rstn = 1;
        wr(16'h2008, 99); wr(16'h200C, 0);
        wr(16'h2004, 32'b0111);                         // ITO | CONT | START
        @(posedge irq_timer); t1 = $time;
        wr(16'h2000, 0);                                // clear TO
        if (irq_timer) begin $display("ERR irq not cleared"); errors = errors + 1; end
        @(posedge irq_timer); t2 = $time;
        $display("TO period = %0d clocks (expect 100)", (t2 - t1) / 10);
        if ((t2 - t1) / 10 != 100) errors = errors + 1;
        rd(16'h2000); $display("status = %b (RUN TO)", rv[1:0]);
        if (rv[1:0] != 2'b11) errors = errors + 1;
        wr(16'h2010, 0); rd(16'h2010); $display("snapl = %0d", rv); if (rv > 99) errors = errors + 1;
        rd(16'h2008); if (rv != 99) errors = errors + 1;
        rd(16'h0070); if (rv != 32'hDE10C0DE) begin $display("ERR ID %h", rv); errors = errors + 1; end
        wr(16'h2004, 32'b1000); wr(16'h2000, 0);        // STOP, clear TO
        repeat (300) @(posedge clk);
        rd(16'h2000); $display("after STOP status = %b", rv[1:0]); if (rv[1:0] != 2'b00) errors = errors + 1;
        if (errors) $display("TIMER TEST FAILED (%0d)", errors); else $display("TIMER TEST PASSED");
        $finish;
    end
endmodule
