# AXI4-Lite Slave Architecture

```mermaid
flowchart LR
  M[AXI4-Lite Master / CPU] -->|AWADDR, AWVALID| AW[AW Channel Capture]
  AW -->|AWREADY| M
  M -->|WDATA, WSTRB, WVALID| W[W Channel Capture]
  W -->|WREADY| M
  AW --> WC[Write Control FSM]
  W --> WC
  WC --> D{Address Decode}
  D -->|0x00-0x1C| RF[8 x 32-bit Register File]
  D -->|Invalid or unaligned| WE[Write Error Response]
  RF -->|OKAY| BR[B Channel Response]
  WE -->|SLVERR| BR
  BR -->|BRESP, BVALID| M
  M -->|BREADY| BR

  M -->|ARADDR, ARVALID| AR[AR Channel Capture]
  AR -->|ARREADY| M
  AR --> RC[Read Control FSM]
  RC --> D
  RF --> RR[R Channel Response]
  D -->|Invalid or unaligned| RE[Read Error Response]
  RE -->|SLVERR| RR
  RR -->|RDATA, RRESP, RVALID| M
  M -->|RREADY| RR

  subgraph DUT[AXI4-Lite Slave DUT]
    AW
    W
    WC
    AR
    RC
    D
    RF
    BR
    RR
    WE
    RE
  end

  subgraph UVM[UVM Verification Environment]
    SQ[Sequencer]
    DR[Driver]
    MO[Monitor]
    SB[Scoreboard / Reference Model]
    CV[Functional Coverage]
    SQ --> DR
    DR --> DUT
    DUT --> MO
    MO --> SB
    MO --> CV
  end
```

## Data flow

- Write address and write data are captured independently. The write transaction executes only after both channels are available.
- The address decoder accepts aligned offsets `0x00`, `0x04`, ..., `0x1C` and selects one of eight registers.
- `WSTRB` controls byte-level updates; unselected byte lanes retain their previous values.
- Invalid or unaligned accesses return `SLVERR` (`2'b10`).
- Read and write response channels support back-pressure through `BREADY` and `RREADY`.
- The UVM monitor publishes completed transactions to the scoreboard and coverage collector.
