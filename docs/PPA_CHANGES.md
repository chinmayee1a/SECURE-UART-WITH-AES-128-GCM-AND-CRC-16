# Secure UART PPA changes

This document records the original FINAL_6 to FINAL_7 development comparison. The current repository layout and run commands are in the [project README](../README.md).

These files replace the RTL files of the same name in FINAL_6 (FINAL_7 already contains them). The ports of `secure_uart_top` are unchanged, plus two new parameters, so `tb_top.sv` and the class-based testbench need no edits.

## What changed

| Block | Before (FINAL_6) | After | Main gain |
|---|---|---|---|
| `aes128.sv` | 10 rounds unrolled in one cycle | 1 round per cycle, key schedule on the fly; the state register doubles as the ciphertext output; no reset on datapath | Timing (1 round of logic instead of 10), area |
| `aes_gcm_128_ext.sv` | 4 AES cores; registers for H, tag mask, 2 keystreams, 2 work copies, 2 ciphertext and 2 plaintext copies | 1 shared AES core; each AES result goes straight into its final register; AES/GHASH inputs selected by muxes from a job/block counter | Area (about 3/4 of AES gone), registers |
| `ghash.sv` | Full 128×128 GF multiply in 1 cycle | Digit-serial, `DIGIT` bits per cycle (default 8, so 16 cycles per block), start/done handshake | Area (GHASH was 0.6M units) |
| `secure_uart_top.sv` | 79-byte `packet[]` and `received[]` arrays, 77-cycle CRC passes, copies of received fields and plaintext | TX bytes muxed from existing registers; RX shift register keeps only the 76 bytes GCM needs; CRC calculated one byte at a time; plaintext outputs = GCM output gated by `plaintext_valid`; fault injection behind `ENABLE_FAULT_INJECT` | Registers, area |
| `uart_fsm.sv` | Fixed 10-bit counters, `rx` used directly | `$clog2`-sized counters, 2-flop synchronizer on `rx`, no reset on data registers | Robustness, small area |

`aes_gcm_128_ext` now has `data_out0/1` instead of `ciphertext0/1` and `plaintext_out0/1`. It holds the ciphertext when encrypting and the not-yet-authenticated plaintext when decrypting. Only `secure_uart_top` uses this module, and it releases plaintext only when `auth_ok` is set.

## New parameters on `secure_uart_top`

| Parameter | Default | Use |
|---|---|---|
| `ENABLE_FAULT_INJECT` | 1 | Keep 1 for the testbench. Set 0 for production synthesis: the `fault_inject` port is ignored and its logic is removed. |
| `GHASH_DIGIT` | 8 | GHASH bits per cycle (1, 2, 4, 8, 16, 32, 64 or 128). Larger means faster but bigger. |

For synthesis, also set the real `CLK_FREQ` and `BAUD_RATE` (for example 100_000_000 and 115200) so the UART counters are sized correctly.

## Latency

| | FINAL_6 | New |
|---|---|---|
| GCM operation (start → done) | about 13 cycles | about 121 cycles (DIGIT = 8) |
| Full packet, start → tx_done, at 10 clocks per bit | 8,242 cycles | 8,305 cycles (+0.8%) |

The 77-cycle CRC passes are gone, which offsets most of the extra GCM latency.

## Verification done

1. `tb_gcm_unit.sv`: AES and GCM against Python `cryptography` (FIPS-197 vector, 200 AES vectors, 200 GCM encrypt/decrypt/tampered-tag vectors). Passes for GHASH_DIGIT = 1, 8, 16 and 128.
2. `tb_equiv.sv`: the FINAL_6 top and the new top driven side by side with the same stimulus: a clean packet, each fault-inject mode, 80 random cases with channel bit flips, and a reset mid-packet. It compares all 79 transmitted bytes and every verdict (crc_error, auth_error, plaintext_valid, plaintext). Result: 85 cases, 6,906 checks, 0 mismatches. A planted bug (C1/C2 field swap) is caught on the first clean packet.
3. Your class-based testbench in Verilator 5.020 (historical harness adaptations for mailbox syntax, random stimulus generation, and the virtual-interface loopback assignment): default run 55/55 cases, 709/709 checks; five seeds with `+RANDOM_COUNT=20 +FAULT_COUNT=100` gave 145/145 cases and 1,889/1,889 checks each. No assertion failures.
4. Not yet run: Xcelium. Run it before re-synthesizing.

`strip_sva.py` removes SVA blocks and renames the old modules with an `old_` prefix so both versions compile in one Icarus run.

## Rough size comparison (Yosys + ABC, generic gates)

Same settings as the FINAL_6 Genus run, hierarchical synthesis. The detailed comparison from the original development workspace is separate from the archived Genus reports in this repository.

| | FINAL_6 | FINAL_7 |
|---|---|---|
| Total cells | 430,297 | 20,850 (20.6× fewer) |
| Flip-flops | 4,707 | 2,688 |
| AES logic depth (gate levels) | 129 | 16 |

These are not Genus numbers. Use them as a ratio, then run `run_genus.tcl` for real figures.

## Genus

`run_genus.tcl` does all of this; you only set the library path and the top:

1. Synthesizes `filelist_syn.f` (no `crc16.sv`, which nothing instantiates).
2. Uses `secure_uart_top_syn` by default: `ENABLE_FAULT_INJECT=0`, 100 MHz, 115200 baud. Set `TOP secure_uart_top` to use the same settings as the FINAL_6 run.
3. Turns on clock-gating insertion before `syn_generic`.
4. Optionally loads switching activity from a VCD before `report_power`.
5. Writes `qor`, `timing`, `area`, `gates`, `clock_gating` and `power` reports, plus the mapped netlist and SDC, to `genus_out/`.
