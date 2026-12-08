# AXI4-Lite Slave

This project contains an AXI4-Lite slave with eight 32-bit registers at byte offsets `0x00` through `0x1C`.

Features:

- Independent AW and W channel capture
- B and R response channels with back-pressure support
- Full 4-byte `WSTRB` merge behavior
- `SLVERR` for unaligned or out-of-bounds addresses
- Self-checking SystemVerilog testbench covering all eight registers, byte strobes, independent channel order, overwrite, and error responses

Example with Icarus Verilog:

```text
iverilog -g2012 -s tb_axi4_lite_slave -o simv rtl/axi4_lite_slave.sv tb/tb_axi4_lite_slave.sv
vvp simv
```

## UVM testbench

UVM sources are in `tb/axi4_lite_uvm_pkg.sv` and `tb/tb_axi4_lite_uvm.sv`. They provide an agent, independent AW/W-capable driver, monitor, reference-model scoreboard, functional coverage, and smoke sequence. Compile the RTL, interface, package, and top with your simulator's UVM library, then run with `+UVM_TESTNAME=axi_test`.

## Architecture

See [docs/architecture.md](docs/architecture.md) for the AXI4-Lite data path, register file, response handling, and UVM verification architecture.
