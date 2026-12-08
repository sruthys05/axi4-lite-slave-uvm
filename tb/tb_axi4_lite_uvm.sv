`timescale 1ns/1ps
module tb_axi4_lite_uvm;
  import uvm_pkg::*;
  import axi4_lite_uvm_pkg::*;
  logic clk=0;
  always #5 clk=~clk;
  axi4_lite_if vif(clk);

  axi4_lite_slave dut (
    .aclk(clk), .aresetn(vif.aresetn),
    .s_axi_awaddr(vif.awaddr), .s_axi_awvalid(vif.awvalid), .s_axi_awready(vif.awready),
    .s_axi_wdata(vif.wdata), .s_axi_wstrb(vif.wstrb), .s_axi_wvalid(vif.wvalid), .s_axi_wready(vif.wready),
    .s_axi_bresp(vif.bresp), .s_axi_bvalid(vif.bvalid), .s_axi_bready(vif.bready),
    .s_axi_araddr(vif.araddr), .s_axi_arvalid(vif.arvalid), .s_axi_arready(vif.arready),
    .s_axi_rdata(vif.rdata), .s_axi_rresp(vif.rresp), .s_axi_rvalid(vif.rvalid), .s_axi_rready(vif.rready));

  initial begin
    vif.aresetn=0; repeat(3) @(negedge clk); vif.aresetn=1;
  end
  initial begin
    uvm_config_db#(virtual axi4_lite_if)::set(null,"*","vif",vif);
    run_test("axi_test");
  end
endmodule
