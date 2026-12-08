`timescale 1ns/1ps
module tb_axi4_lite_slave;
  logic clk = 0, rstn = 0;
  always #5 clk = ~clk;

  logic [31:0] awaddr, wdata, araddr, rdata;
  logic [3:0] wstrb;
  logic awvalid, awready, wvalid, wready, bvalid, bready;
  logic arvalid, arready, rvalid, rready;
  logic [1:0] bresp, rresp;
  int errors = 0;

  axi4_lite_slave dut (.*,
    .aclk(clk), .aresetn(rstn),
    .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
    .s_axi_wdata(wdata), .s_axi_wstrb(wstrb), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
    .s_axi_bresp(bresp), .s_axi_bvalid(bvalid), .s_axi_bready(bready),
    .s_axi_araddr(araddr), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
    .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rvalid(rvalid), .s_axi_rready(rready));

  task automatic write(input [31:0] addr, input [31:0] data, input [3:0] strb,
                       input [1:0] expected_resp = 2'b00, input bit w_first = 0);
    awaddr = addr; wdata = data; wstrb = strb; awvalid = 0; wvalid = 0;
    if (w_first) begin
      @(negedge clk); wvalid = 1; while (!wready) @(negedge clk); @(negedge clk); wvalid = 0;
      wvalid = 0; awvalid = 1; while (!awready) @(negedge clk); @(negedge clk); awvalid = 0;
    end else begin
      @(negedge clk); awvalid = 1; wvalid = 1;
      while (!(awready && wready)) @(negedge clk);
      @(negedge clk); awvalid = 0; wvalid = 0;
    end
    bready = 1; while (!bvalid) @(negedge clk);
    if (bresp !== expected_resp) begin $error("Write response mismatch"); errors++; end
    @(negedge clk); bready = 0;
  endtask

  task automatic read(input [31:0] addr, input [31:0] expected_data, input [1:0] expected_resp = 2'b00);
    araddr = addr; arvalid = 1; rready = 1;
    while (!arready) @(negedge clk); @(negedge clk); arvalid = 0;
    while (!rvalid) @(negedge clk);
    if (rdata !== expected_data || rresp !== expected_resp) begin
      $error("Read mismatch addr=%h data=%h resp=%b", addr, rdata, rresp); errors++;
    end
    @(negedge clk); rready = 0;
  endtask

  initial begin
    awaddr=0; wdata=0; wstrb=0; araddr=0; awvalid=0; wvalid=0; bready=0;
    arvalid=0; rready=0;
    repeat (2) @(negedge clk); rstn = 1;
    write(32'h00, 32'h11223344, 4'hF);
    read (32'h00, 32'h11223344);
    write(32'h04, 32'hAABBCCDD, 4'hF, 2'b00, 1);
    write(32'h00, 32'h0000EE00, 4'b0010);
    read (32'h00, 32'h1122EE44);
    write(32'h20, 32'hDEADBEEF, 4'hF, 2'b10);
    read (32'h20, 32'h00000000, 2'b10);
    for (int n = 0; n < 8; n++) begin
      write(n*4, 32'h1000+n, 4'hF);
      read(n*4, 32'h1000+n);
    end
    if (errors == 0) $display("PASS: AXI4-Lite slave tests completed");
    else $fatal(1, "FAIL: %0d errors", errors);
    $finish;
  end
endmodule
