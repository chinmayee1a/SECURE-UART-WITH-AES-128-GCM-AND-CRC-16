package secure_uart_scoreboard_pkg;
  import secure_uart_transaction_pkg::*;
  import secure_uart_monitor_pkg::*;
  class secure_uart_result;
    int unsigned transaction_id; int pass_count; int fail_count;
    function new(); pass_count=0; fail_count=0; endfunction
  endclass

  class secure_uart_scoreboard;
    virtual secure_uart_if vif;
    mailbox #(secure_uart_transaction) expected_q;
    mailbox #(secure_uart_observation) observed_q;
    mailbox #(secure_uart_observation) rx_observed_q;
    mailbox #(secure_uart_result) result_q;
    int unsigned total_passes, total_fails;
    function new(virtual secure_uart_if vif_in, mailbox #(secure_uart_transaction) expq,
                 mailbox #(secure_uart_observation) obsq, mailbox #(secure_uart_observation) rxobsq,
                 mailbox #(secure_uart_result) resq);
      vif=vif_in; expected_q=expq; observed_q=obsq; rx_observed_q=rxobsq; result_q=resq;
      total_passes=0; total_fails=0;
    endfunction
    function void check(input bit ok, input string message, input int unsigned id, input secure_uart_result r);
      if (ok) begin r.pass_count++; total_passes++; $display("  [PASS] %s", message); end
      else begin r.fail_count++; total_fails++; $display("  [FAIL] T%0d: %s", id, message); end
    endfunction
    task run();
      secure_uart_transaction tr; secure_uart_observation obs, rx_obs; secure_uart_result r;
      int i, cycles; bit done_seen, packet_match, wire_match;
      forever begin
        expected_q.get(tr); observed_q.get(obs); rx_observed_q.get(rx_obs);
        r=new(); r.transaction_id=tr.transaction_id;
        $display("\n[MONITOR] T%0d captured %0d/79 UART bytes; framing_error=%0b reset_abort=%0b",
                 tr.transaction_id, obs.observed_count, obs.framing_error, obs.aborted_by_reset);
        if (tr.scenario == SC_RESET_ABORT) begin
          // Let the synchronous reset's nonblocking assignments settle before checking outputs.
          repeat (1) @(negedge vif.clk);
          check(obs.aborted_by_reset, "monitor aborts partial serial packet on reset", tr.transaction_id, r);
          check(!vif.plaintext_valid && vif.plaintext_out0=='0 && vif.plaintext_out1=='0,
                "reset leaves plaintext release and outputs cleared", tr.transaction_id, r);
          check(!vif.busy, "controller is idle after reset", tr.transaction_id, r);
          result_q.put(r);
          continue;
        end
        done_seen=0;
        for (cycles=0; cycles<50000; cycles++) begin
          @(negedge vif.clk);
          if (vif.tx_done === 1'b1) begin done_seen=1; break; end
        end
        check(done_seen, "controller completes before timeout", tr.transaction_id, r);
        check(!obs.aborted_by_reset, "serial capture completed without reset abort", tr.transaction_id, r);
        check(!obs.framing_error, "UART start/data/stop framing is valid", tr.transaction_id, r);
        check(obs.observed_count==79, "exactly 79 UART bytes observed", tr.transaction_id, r);
        packet_match=(obs.observed_count==79);
        for (i=0; i<obs.observed_count; i++) begin
          if (obs.bytes[i] !== tr.expected_packet[i]) begin
            packet_match=0;
            $display("  [BYTE MISMATCH] index=%0d expected=%02h observed=%02h", i, tr.expected_packet[i], obs.bytes[i]);
          end
        end
        check(packet_match, "serial packet equals independent reference packet byte-for-byte", tr.transaction_id, r);
        // The RX line (after the channel) must carry exactly the predicted packet.
        // This proves the channel corrupted the intended bits and nothing else.
        wire_match = (rx_obs.observed_count==79) && !rx_obs.framing_error;
        for (i=0; i<rx_obs.observed_count; i++) begin
          if (rx_obs.bytes[i] !== tr.wire_packet[i]) begin
            wire_match=0;
            $display("  [RX LINE MISMATCH] index=%0d expected=%02h observed=%02h", i, tr.wire_packet[i], rx_obs.bytes[i]);
          end
        end
        check(wire_match, "RX line carries the predicted (channel-modified) packet byte-for-byte", tr.transaction_id, r);
        check(tr.expected_packet[0]===8'hA5, "reference packet start marker is A5", tr.transaction_id, r);
        check({tr.expected_packet[77],tr.expected_packet[78]}===tr.expected_crc,
              "CRC-16 is appended high byte then low byte", tr.transaction_id, r);
        // Test-quality checks: the injected fault must actually produce the intended
        // kind of rejection in the independent prediction, otherwise the test is weak.
        if (tr.fault_kind==FK_CRC_ERR || tr.fault_mode==2'd1 || tr.fault_mode==2'd3)
          check(tr.exp_crc_error, "injected fault is predicted to fail the CRC/marker check", tr.transaction_id, r);
        else if (tr.fault_kind==FK_AUTH_TAMPER || tr.fault_mode==2'd2)
          check(!tr.exp_crc_error && tr.exp_auth_error,
                "tamper with repaired CRC is predicted to reach GCM and fail authentication", tr.transaction_id, r);
        else begin
          check(tr.exp_plaintext_valid, "clean packet is predicted to be accepted", tr.transaction_id, r);
          check(tr.exp_p0===tr.plaintext0 && tr.exp_p1===tr.plaintext1,
                "reference decryption recovers the original plaintext", tr.transaction_id, r);
        end
        // DUT receiver verdict versus the independent prediction.
        check(vif.crc_error===tr.exp_crc_error,
              $sformatf("crc_error=%0b matches prediction", tr.exp_crc_error), tr.transaction_id, r);
        check(vif.auth_error===tr.exp_auth_error,
              $sformatf("auth_error=%0b matches prediction", tr.exp_auth_error), tr.transaction_id, r);
        check(vif.plaintext_valid===tr.exp_plaintext_valid,
              $sformatf("plaintext_valid=%0b matches prediction", tr.exp_plaintext_valid), tr.transaction_id, r);
        check(vif.plaintext_out0===tr.exp_p0 && vif.plaintext_out1===tr.exp_p1,
              tr.exp_plaintext_valid ? "recovered plaintext matches prediction"
                                     : "plaintext outputs are cleared after rejection", tr.transaction_id, r);
        $display("[DUT] tx_done=%0b busy=%0b plaintext_valid=%0b crc_error=%0b auth_error=%0b",
                 vif.tx_done, vif.busy, vif.plaintext_valid, vif.crc_error, vif.auth_error);
        $display("[DUT] plaintext_out0=%032h", vif.plaintext_out0);
        $display("[DUT] plaintext_out1=%032h", vif.plaintext_out1);
        result_q.put(r);
      end
    endtask
  endclass
endpackage
