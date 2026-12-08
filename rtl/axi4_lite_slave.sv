`timescale 1ns/1ps

module axi4_lite_slave #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
) (
  input  logic                   aclk,
  input  logic                   aresetn,

  input  logic [ADDR_WIDTH-1:0] s_axi_awaddr,
  input  logic                   s_axi_awvalid,
  output logic                   s_axi_awready,
  input  logic [DATA_WIDTH-1:0] s_axi_wdata,
  input  logic [DATA_WIDTH/8-1:0] s_axi_wstrb,
  input  logic                   s_axi_wvalid,
  output logic                   s_axi_wready,
  output logic [1:0]             s_axi_bresp,
  output logic                   s_axi_bvalid,
  input  logic                   s_axi_bready,

  input  logic [ADDR_WIDTH-1:0] s_axi_araddr,
  input  logic                   s_axi_arvalid,
  output logic                   s_axi_arready,
  output logic [DATA_WIDTH-1:0] s_axi_rdata,
  output logic [1:0]             s_axi_rresp,
  output logic                   s_axi_rvalid,
  input  logic                   s_axi_rready
);
  localparam int STRB_WIDTH = DATA_WIDTH / 8;
  localparam logic [1:0] OKAY = 2'b00;
  localparam logic [1:0] SLVERR = 2'b10;

  logic [DATA_WIDTH-1:0] regs [0:7];
  logic                  aw_pending, w_pending;
  logic [ADDR_WIDTH-1:0] awaddr_q;
  logic [DATA_WIDTH-1:0] wdata_q;
  logic [STRB_WIDTH-1:0] wstrb_q;

  function automatic logic valid_addr(input logic [ADDR_WIDTH-1:0] addr);
    valid_addr = (addr[1:0] == 2'b00) && (addr[ADDR_WIDTH-1:2] < 8);
  endfunction

  assign s_axi_awready = !aw_pending && !s_axi_bvalid;
  assign s_axi_wready  = !w_pending  && !s_axi_bvalid;
  assign s_axi_arready = !s_axi_rvalid;

  always_ff @(posedge aclk or negedge aresetn) begin : write_fsm
    int i;
    if (!aresetn) begin
      aw_pending   <= 1'b0;
      w_pending    <= 1'b0;
      awaddr_q     <= '0;
      wdata_q      <= '0;
      wstrb_q      <= '0;
      s_axi_bvalid <= 1'b0;
      s_axi_bresp  <= OKAY;
      for (i = 0; i < 8; i++) regs[i] <= '0;
    end else begin
      if (s_axi_awready && s_axi_awvalid) begin
        aw_pending <= 1'b1;
        awaddr_q   <= s_axi_awaddr;
      end
      if (s_axi_wready && s_axi_wvalid) begin
        w_pending <= 1'b1;
        wdata_q   <= s_axi_wdata;
        wstrb_q   <= s_axi_wstrb;
      end

      if (!s_axi_bvalid && (aw_pending || (s_axi_awready && s_axi_awvalid)) &&
          (w_pending || (s_axi_wready && s_axi_wvalid))) begin
        if (valid_addr(aw_pending ? awaddr_q : s_axi_awaddr)) begin
          for (i = 0; i < STRB_WIDTH; i++) begin
            if ((w_pending ? wstrb_q[i] : s_axi_wstrb[i]))
              regs[(aw_pending ? awaddr_q : s_axi_awaddr) >> 2][8*i +: 8] <=
                (w_pending ? wdata_q : s_axi_wdata)[8*i +: 8];
          end
          s_axi_bresp <= OKAY;
        end else begin
          s_axi_bresp <= SLVERR;
        end
        s_axi_bvalid <= 1'b1;
        aw_pending   <= 1'b0;
        w_pending    <= 1'b0;
      end

      if (s_axi_bvalid && s_axi_bready)
        s_axi_bvalid <= 1'b0;
    end
  end

  always_ff @(posedge aclk or negedge aresetn) begin : read_fsm
    if (!aresetn) begin
      s_axi_rvalid <= 1'b0;
      s_axi_rdata  <= '0;
      s_axi_rresp  <= OKAY;
    end else begin
      if (s_axi_arready && s_axi_arvalid) begin
        s_axi_rvalid <= 1'b1;
        if (valid_addr(s_axi_araddr)) begin
          s_axi_rdata <= regs[s_axi_araddr >> 2];
          s_axi_rresp <= OKAY;
        end else begin
          s_axi_rdata <= '0;
          s_axi_rresp <= SLVERR;
        end
      end else if (s_axi_rvalid && s_axi_rready) begin
        s_axi_rvalid <= 1'b0;
      end
    end
  end
endmodule
