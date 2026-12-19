# Secure UART · SystemVerilog RTL and ASIC Verification

Secure UART is a SystemVerilog design that encrypts and authenticates a fixed 32-byte payload, sends it over an 8-N-1 UART, and releases the recovered plaintext after authentication. The project includes synthesizable RTL, a self-checking verification environment, and a Cadence Genus synthesis flow.

| Milestone | Recorded result |
| --- | --- |
| Functional regression | **55/55 cases** and **709/709 scoreboard checks** in a historical Verilator run with harness adaptations |
| ASIC synthesis | **100 MHz** target met with **+2.9097 ns** reported setup slack at the typical corner |
| Mapped implementation | **17,562** leaf cells, including **2,517** sequential cells |

## Architecture

```mermaid
flowchart TD
    IN[Capture transaction] --> ENC[AES-GCM encrypt and tag]
    ENC --> TX[Select bytes and stream CRC into UART TX]
    TX --> RX[UART RX and packet assembly]
    RX --> CRC{Marker and CRC pass?}
    CRC -->|Yes| AUTH{GCM authentication passes?}
    CRC -->|No| ERR[Report error and complete]
    AUTH -->|Yes| OUT[Release plaintext and complete]
    AUTH -->|No| ERR
```

1. The controller captures a key, a 96-bit IV, a 128-bit AAD block, and two 128-bit plaintext blocks on an accepted `tx_start`.
2. GCM encrypts the data and produces a 128-bit authentication tag. The engine shares one iterative AES datapath and uses digit-serial GHASH. The packet controller updates CRC one byte at a time.
3. UART transmits and receives bytes in lockstep. The controller advances its packet index after the corresponding byte arrives at the RX pin. The testbench provides that loopback through a verification-controlled serial channel.
4. The receiver checks the marker and CRC, then verifies the GCM tag. Plaintext outputs are enabled by `plaintext_valid` after successful authentication. `tx_done` indicates completion and can accompany a rejection.

The fixed packet is **79 bytes**. Fields are sent most-significant byte first, and each UART byte is sent least-significant bit first.

| Byte positions | Field |
| --- | --- |
| 0 | Start marker `0xA5` |
| 1–12 | IV |
| 13–28 | AAD |
| 29–44 | Ciphertext block 0 |
| 45–60 | Ciphertext block 1 |
| 61–76 | Authentication tag |
| 77–78 | CRC-16, high byte first, covering bytes 0–76 |

The datapath reuses one AES round circuit and one AES engine across the GCM jobs. GHASH processes eight bits per clock in the production configuration. These choices trade crypto latency for shared logic. At 115,200 baud, the UART frame bits account for about 6.86 ms per packet before inter-byte gaps, so the serial link dominates transaction time. See the [microarchitecture comparison](docs/PPA_CHANGES.md) for the storage and CRC changes.

## Repository layout

| Path | Contents |
| --- | --- |
| [rtl/](rtl/) | UART FSMs, packet controller, AES, GHASH, GCM, and synthesis wrapper |
| [dv/](dv/) | Driver, monitors, channel, reference model, scoreboard, assertions, and regression |
| [synth/](synth/) | Cadence Genus Tcl flow and SDC |
| [reports/](reports/) | Archived Genus timing, area, gate, QoR, and power reports |
| [docs/PPA_CHANGES.md](docs/PPA_CHANGES.md) | Historical microarchitecture comparison and validation notes |

## Run the verification bench

Run from the repository root with Cadence Xcelium available.

```bash
xrun -clean -sv -timescale 1ns/1ps -access +rwc -top tb_top -f filelist.f -l secure_uart_xrun.log
```

The testbench uses 10 core clocks per UART bit and SystemVerilog classes, typed mailboxes, and a virtual interface. The driver applies transactions, and independent waveform monitors decode TX and RX on either side of the test channel. The scoreboard compares both byte streams, receiver status, and plaintext against the reference model. Assertions check cycle-level behavior such as withholding plaintext on error and issuing a one-cycle UART RX valid pulse.

The regression covers known-answer checks of the reference functions, directed and randomized clean packets, CRC and authentication rejection, reset during transmission, and recovery. The expected result for a clean packet includes an exact comparison of all 79 transmitted bytes.

Set `+RANDOM_COUNT=N` and `+FAULT_COUNT=N` to vary regression size. The historical Verilator 5.020 run recorded **55/55 cases** and **709/709 scoreboard checks** with simulator-specific harness adaptations. See the [validation notes](docs/PPA_CHANGES.md#verification-done) for details. A fresh Xcelium result for this repository layout is pending.

## Synthesize with Genus

Set `LIB_DIR` and `LIB_FILE` in [synth/run_genus.tcl](synth/run_genus.tcl) to your locally available technology library. Then run from the repository root.

```bash
genus -files synth/run_genus.tcl -log genus_run
```

The default top is `secure_uart_top_syn`, configured for a **100 MHz** clock, **115,200 baud**, an eight-bit GHASH digit, and internal test fault injection disabled. The flow reads [filelist_syn.f](filelist_syn.f), applies [synth/constraints.sdc](synth/constraints.sdc), runs generic synthesis, technology mapping, and optimization, and writes outputs to `genus_out/`.

| Metric | Archived typical-corner synthesis result |
| --- | ---: |
| Clock target | 100 MHz (10 ns) |
| Worst reported setup slack | +2.9097 ns |
| Setup violating paths | 0 |
| Leaf cells | 17,562 |
| Mapped cell area | 391,806.678 library area units |
| Estimated synthesis power | 59.3343 mW |

The [worst reported setup path](reports/timing.rpt) runs from the AES round counter to an AES state register. See the [QoR report](reports/qor.rpt) for the run summary and the [power report](reports/power.rpt) for the synthesis estimate. The workload activity used by that power run is undocumented. Post-route timing and power require physical implementation and extracted parasitics.

## Current scope

- This version supports a fixed packet and a lockstep TX/RX controller. A missing RX byte can leave the controller waiting, and the RTL receiver does not report a low stop bit.
- The system integrating the block must supply a unique IV for each message under a given key.
- Technology libraries and generated mapped files are kept outside the source repository. Synthesis regenerates the mapped outputs with an available library.

## License

This project is available under the [MIT License](LICENSE).
