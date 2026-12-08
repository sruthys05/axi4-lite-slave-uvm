package axi4_lite_uvm_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class axi_item extends uvm_sequence_item;
    rand bit is_write;
    rand bit [31:0] addr;
    rand bit [31:0] data;
    rand bit [3:0] strb;
    bit [1:0] resp;
    bit [31:0] observed_data;

    constraint aligned { addr[1:0] == 2'b00; }
    `uvm_object_utils_begin(axi_item)
      `uvm_field_int(is_write, UVM_DEFAULT)
      `uvm_field_int(addr, UVM_DEFAULT)
      `uvm_field_int(data, UVM_DEFAULT)
      `uvm_field_int(strb, UVM_DEFAULT)
      `uvm_field_int(resp, UVM_DEFAULT)
      `uvm_field_int(observed_data, UVM_DEFAULT)
    `uvm_object_utils_end
    function new(string name="axi_item"); super.new(name); endfunction
  endclass

  class axi_sequencer extends uvm_sequencer #(axi_item);
    `uvm_component_utils(axi_sequencer)
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
  endclass

  class axi_driver extends uvm_driver #(axi_item);
    `uvm_component_utils(axi_driver)
    virtual axi4_lite_if vif;
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual axi4_lite_if)::get(this,"","vif",vif))
        `uvm_fatal("NOVIF","AXI virtual interface not configured")
    endfunction
    task reset_signals();
      vif.awvalid <= 0; vif.wvalid <= 0; vif.bready <= 0;
      vif.arvalid <= 0; vif.rready <= 0;
    endtask
    task drive_write(axi_item t);
      bit aw_done, w_done;
      aw_done = 0; w_done = 0;
      fork
        begin
          @(negedge vif.aclk); vif.awaddr <= t.addr; vif.awvalid <= 1;
          while (!vif.awready) @(negedge vif.aclk);
          @(negedge vif.aclk); vif.awvalid <= 0; aw_done = 1;
        end
        begin
          repeat ($urandom_range(0,2)) @(negedge vif.aclk);
          vif.wdata <= t.data; vif.wstrb <= t.strb; vif.wvalid <= 1;
          while (!vif.wready) @(negedge vif.aclk);
          @(negedge vif.aclk); vif.wvalid <= 0; w_done = 1;
        end
      join
      vif.bready <= 1;
      while (!vif.bvalid) @(negedge vif.aclk);
      t.resp = vif.bresp;
      @(negedge vif.aclk); vif.bready <= 0;
    endtask
    task drive_read(axi_item t);
      @(negedge vif.aclk); vif.araddr <= t.addr; vif.arvalid <= 1;
      while (!vif.arready) @(negedge vif.aclk);
      @(negedge vif.aclk); vif.arvalid <= 0; vif.rready <= 1;
      while (!vif.rvalid) @(negedge vif.aclk);
      t.resp = vif.rresp; t.observed_data = vif.rdata;
      @(negedge vif.aclk); vif.rready <= 0;
    endtask
    task run_phase(uvm_phase phase);
      reset_signals();
      forever begin
        seq_item_port.get_next_item(req);
        if (req.is_write) drive_write(req); else drive_read(req);
        seq_item_port.item_done();
      end
    endtask
  endclass

  class axi_monitor extends uvm_monitor;
    `uvm_component_utils(axi_monitor)
    virtual axi4_lite_if vif;
    uvm_analysis_port #(axi_item) ap;
    function new(string name, uvm_component parent); super.new(name,parent); ap=new("ap",this); endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual axi4_lite_if)::get(this,"","vif",vif))
        `uvm_fatal("NOVIF","AXI virtual interface not configured")
    endfunction
    task run_phase(uvm_phase phase);
      axi_item w; bit [31:0] saved_addr, saved_data; bit [3:0] saved_strb;
      bit have_aw=0, have_w=0;
      forever begin
        @(posedge vif.aclk);
        if (vif.awvalid && vif.awready) begin saved_addr=vif.awaddr; have_aw=1; end
        if (vif.wvalid && vif.wready) begin saved_data=vif.wdata; saved_strb=vif.wstrb; have_w=1; end
        if (have_aw && have_w && vif.bvalid && vif.bready) begin
          w=axi_item::type_id::create("mon_write"); w.is_write=1; w.addr=saved_addr;
          w.data=saved_data; w.strb=saved_strb; w.resp=vif.bresp; ap.write(w);
          have_aw=0; have_w=0;
        end
        if (vif.arvalid && vif.arready) begin
          w=axi_item::type_id::create("mon_read"); w.is_write=0; w.addr=vif.araddr;
          @(posedge vif.aclk); while (!vif.rvalid) @(posedge vif.aclk);
          w.resp=vif.rresp; w.observed_data=vif.rdata; ap.write(w);
        end
      end
    endtask
  endclass

  class axi_agent extends uvm_agent;
    `uvm_component_utils(axi_agent)
    axi_sequencer sqr; axi_driver drv; axi_monitor mon;
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase); sqr=axi_sequencer::type_id::create("sqr",this);
      drv=axi_driver::type_id::create("drv",this); mon=axi_monitor::type_id::create("mon",this);
    endfunction
    function void connect_phase(uvm_phase phase); drv.seq_item_port.connect(sqr.seq_item_export); endfunction
  endclass

  class axi_scoreboard extends uvm_component;
    `uvm_component_utils(axi_scoreboard)
    uvm_analysis_imp #(axi_item, axi_scoreboard) imp;
    bit [31:0] model [0:7];
    function new(string name, uvm_component parent); super.new(name,parent); imp=new("imp",this); endfunction
    function void build_phase(uvm_phase phase); foreach(model[i]) model[i]='0; endfunction
    function void write(axi_item t);
      int idx;
      if (t.addr[1:0] != 0 || t.addr[31:5] != 0) begin
        if (t.resp != 2'b10) `uvm_error("RESP","Expected SLVERR for invalid address")
        return;
      end
      idx=t.addr[4:2];
      if (t.is_write) begin
        if (t.resp != 2'b00) `uvm_error("RESP","Expected OKAY write response")
        else begin
          for (int b=0;b<4;b++) if(t.strb[b]) model[idx][8*b +: 8]=t.data[8*b +: 8];
        end
      end else begin
        if (t.resp != 2'b00 || t.observed_data !== model[idx])
          `uvm_error("READ",$sformatf("addr=%h expected=%h got=%h resp=%b",t.addr,model[idx],t.observed_data,t.resp))
      end
    endfunction
  endclass

  class axi_coverage extends uvm_subscriber #(axi_item);
    `uvm_component_utils(axi_coverage)
    axi_item sample_item;
    covergroup cg;
      cp_kind: coverpoint sample_item.is_write;
      cp_addr: coverpoint sample_item.addr {
        bins regs[] = {[0:28]}; bins oob = {[32:$]};
      }
      cp_resp: coverpoint sample_item.resp;
      cp_strb: coverpoint sample_item.strb iff (sample_item.is_write);
      kind_x_resp: cross cp_kind, cp_resp;
    endgroup
    function new(string name, uvm_component parent); super.new(name,parent); cg=new(); endfunction
    function void write(axi_item t); sample_item=t; cg.sample(); endfunction
  endclass

  class axi_env extends uvm_env;
    `uvm_component_utils(axi_env)
    axi_agent agent; axi_scoreboard sb; axi_coverage cov;
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase); agent=axi_agent::type_id::create("agent",this); sb=axi_scoreboard::type_id::create("sb",this); cov=axi_coverage::type_id::create("cov",this); endfunction
    function void connect_phase(uvm_phase phase); agent.mon.ap.connect(sb.imp); agent.mon.ap.connect(cov.analysis_export); endfunction
  endclass

  class axi_smoke_seq extends uvm_sequence #(axi_item);
    `uvm_object_utils(axi_smoke_seq)
    function new(string name="axi_smoke_seq"); super.new(name); endfunction
    task body();
      axi_item t;
      for (int i=0;i<8;i++) begin
        t=axi_item::type_id::create("wr"); start_item(t); t.is_write=1; t.addr=i*4; t.data=32'h1000+i; t.strb=4'hF; finish_item(t);
        t=axi_item::type_id::create("rd"); start_item(t); t.is_write=0; t.addr=i*4; finish_item(t);
      end
      t=axi_item::type_id::create("byte_wr"); start_item(t); t.is_write=1; t.addr=0; t.data=32'h00EE0000; t.strb=4'b0100; finish_item(t);
      t=axi_item::type_id::create("oob_wr"); start_item(t); t.is_write=1; t.addr=32'h20; t.data='1; t.strb=4'hF; finish_item(t);
      t=axi_item::type_id::create("oob_rd"); start_item(t); t.is_write=0; t.addr=32'h20; finish_item(t);
    endtask
  endclass

  class axi_test extends uvm_test;
    `uvm_component_utils(axi_test)
    axi_env env;
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase); super.build_phase(phase); env=axi_env::type_id::create("env",this); endfunction
    task run_phase(uvm_phase phase);
      axi_smoke_seq seq=axi_smoke_seq::type_id::create("seq");
      phase.raise_objection(this); wait(env.agent.drv.vif.aresetn); seq.start(env.agent.sqr); phase.drop_objection(this);
    endtask
  endclass
endpackage
