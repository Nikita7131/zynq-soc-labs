`timescale 1ns / 1ps
// tb_video.v - video_sys: a frame from in.hex goes in through AXI (edge off, then on),
// the pixel buffer is read back through AXI into out_plain.hex / out_edge.hex
module tb_video;
    reg clk = 0, pclk = 0, rstn = 0;
    always #5 clk = ~clk;
    always #20 pclk = ~pclk;
    reg  [18:0] awaddr = 0, araddr = 0;
    reg  awvalid = 0, wvalid = 0, bready = 1, arvalid = 0, rready = 1;
    reg  [31:0] wdata = 0;
    wire awready, wready, bvalid, arready, rvalid;
    wire [31:0] rdata;
    wire [1:0] bresp, rresp;
    wire [7:0] r, g, b; wire hs, vs, de;
    video_sys dut (.s_axi_aclk(clk), .s_axi_aresetn(rstn),
        .s_axi_awaddr(awaddr), .s_axi_awprot(3'd0), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(4'hF), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
        .s_axi_bresp(bresp), .s_axi_bvalid(bvalid), .s_axi_bready(bready),
        .s_axi_araddr(araddr), .s_axi_arprot(3'd0), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
        .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rvalid(rvalid), .s_axi_rready(rready),
        .pix_clk(pclk), .vid_r(r), .vid_g(g), .vid_b(b), .vid_hs(hs), .vid_vs(vs), .vid_de(de));

    task axi_wr(input [18:0] a, input [31:0] d);
        begin
            @(posedge clk); awaddr <= a; wdata <= d; awvalid <= 1; wvalid <= 1;
            @(posedge clk); while (!(awready && wready)) @(posedge clk);
            awvalid <= 0; wvalid <= 0;
            while (!bvalid) @(posedge clk);
        end
    endtask
    task axi_rd(input [18:0] a, output [31:0] d);
        begin
            @(posedge clk); araddr <= a; arvalid <= 1;
            @(posedge clk); while (!arready) @(posedge clk);
            arvalid <= 0;
            while (!rvalid) @(posedge clk);
            d = rdata;
        end
    endtask

    reg [31:0] img [0:38399];
    reg [31:0] v;
    integer i, f;
    task send_frame;
        begin
            axi_wr(19'h104, 0);
            for (i = 0; i < 38400; i = i + 1) axi_wr(19'h100, img[i]);
        end
    endtask
    task dump(input [8*20:1] name);
        begin
            f = $fopen(name, "w");
            for (i = 0; i < 38400; i = i + 1) begin axi_rd(19'h40000 + i * 4, v); $fwrite(f, "%08x\n", v); end
            $fclose(f);
        end
    endtask
    initial begin
        $readmemh("in.hex", img);
        repeat (5) @(posedge clk); rstn = 1;
        axi_rd(19'h170, v); $display("ID %08x", v);
        axi_rd(19'h068, v); $display("RES %08x", v);
        send_frame; dump("out_plain.hex");
        axi_wr(19'h070, 1); axi_wr(19'h074, 32'h00000400);
        send_frame; dump("out_edge.hex");
        axi_wr(19'h06C, 0);                         // picture: frame must not change
        for (i = 0; i < 38400; i = i + 1) img[i] = 32'hFFFFFFFF;
        send_frame; dump("out_frozen.hex");
        axi_rd(19'h108, v); $display("COUNT %08x", v);
        $display("DONE");
        $finish;
    end
endmodule
