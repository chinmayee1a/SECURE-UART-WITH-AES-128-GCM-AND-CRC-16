package secure_uart_channel_pkg;
  import secure_uart_transaction_pkg::*;

  // Verification-owned serial channel between the DUT's TX output and RX input.
  //
  // For each transaction it receives the per-byte XOR mask built by the reference
  // model. It follows the clean TX waveform byte by byte and, for every data bit
  // that must be corrupted, inverts the RX line for the middle half of that bit
  // period. The receiver samples mid-bit, so it reads the inverted value, while
  // start and stop bits are never touched (the frame itself stays valid).
  class secure_uart_channel;
    virtual secure_uart_if vif;
    mailbox #(secure_uart_transaction) chan_q;
    int unsigned clks_per_bit;
    int unsigned bits_flipped;

    function new(virtual secure_uart_if vif_in, mailbox #(secure_uart_transaction) q, int unsigned cpb=10);
      vif = vif_in; chan_q = q; clks_per_bit = cpb; bits_flipped = 0;
    endfunction

    task run();
      secure_uart_transaction tr;
      bit any; int i;
      forever begin
        chan_q.get(tr);
        vif.chan_flip = 1'b0;
        any = 0;
        for (i = 0; i < 79; i++) if (tr.chan_mask[i] != 8'h00) any = 1;
        if (any) corrupt_packet(tr);
      end
    endtask

    task corrupt_packet(input secure_uart_transaction tr);
      int n, b, cyc, lo, hi, last;
      bit aborted, flip;
      aborted = 0;
      last = clks_per_bit * 9;   // start bit + 8 data bits, measured from the start edge
      for (n = 0; n < 79 && !aborted; n++) begin
        // Line must be high (idle or stop bit) before the next start edge.
        wait (vif.uart_tx_line === 1'b1 || vif.reset === 1'b1);
        if (vif.reset === 1'b1) begin aborted = 1; break; end
        @(negedge vif.uart_tx_line or posedge vif.reset);
        if (vif.reset === 1'b1) begin aborted = 1; break; end
        // Every byte is walked through to the end of its data bits, even when it is
        // not corrupted, so that falling edges inside the data bits are never
        // mistaken for the start edge of the next byte.

        // Count clocks from the start edge and raise chan_flip inside the window
        // [cpb*(1+b) + cpb/4, cpb*(1+b) + 3*cpb/4] for each corrupted data bit b.
        // Changes happen on the falling clock edge to avoid races with the RX sampler.
        for (cyc = 0; cyc <= last && !aborted; cyc++) begin
          @(negedge vif.clk);
          if (vif.reset === 1'b1) begin aborted = 1; break; end
          flip = 0;
          for (b = 0; b < 8; b++) begin
            lo = clks_per_bit*(1+b) + clks_per_bit/4;
            hi = clks_per_bit*(1+b) + (3*clks_per_bit)/4 + 1;
            if (tr.chan_mask[n][b] && cyc >= lo && cyc < hi) flip = 1;
          end
          vif.chan_flip = flip;
        end
        vif.chan_flip = 1'b0;
        if (!aborted && tr.chan_mask[n] != 8'h00) begin
          for (b = 0; b < 8; b++) if (tr.chan_mask[n][b]) bits_flipped++;
          $display("[CHANNEL] T%0d byte %0d: wire value %02h -> %02h (xor %02h)",
                   tr.transaction_id, n, tr.expected_packet[n],
                   tr.expected_packet[n] ^ tr.chan_mask[n], tr.chan_mask[n]);
        end
      end
      vif.chan_flip = 1'b0;
      if (aborted) $display("[CHANNEL] T%0d corruption aborted by reset", tr.transaction_id);
    endtask
  endclass
endpackage
