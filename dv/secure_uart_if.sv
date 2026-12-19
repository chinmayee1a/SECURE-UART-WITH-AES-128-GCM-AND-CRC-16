interface secure_uart_if(input logic clk);
  logic reset;
  logic tx_start;
  logic [1:0] fault_inject;
  logic [127:0] key, aad_block, plaintext0, plaintext1;
  logic [95:0] iv;
  logic busy, tx_done, plaintext_valid, crc_error, auth_error, uart_tx_line;
  logic [127:0] plaintext_out0, plaintext_out1;

  // Verification-owned serial channel: the DUT's TX line reaches its RX input
  // through this XOR. The channel class raises chan_flip in the middle of a
  // chosen data bit to corrupt it on the wire; the monitor still observes the
  // clean uart_tx_line.
  logic uart_rx_line;
  logic chan_flip = 1'b0;
  assign uart_rx_line = uart_tx_line ^ chan_flip;

  // The channel may only disturb the line while the DUT is busy with a packet.
  property p_channel_flip_only_while_busy;
    @(posedge clk) disable iff (reset) chan_flip |-> busy;
  endproperty
  a_channel_flip_only_while_busy: assert property (p_channel_flip_only_while_busy)
    else $error("ASSERTION FAILED: channel corrupted the line while the DUT was idle");

  // Assertions are intentionally in the interface, as requested.
  property p_crc_error_blocks_plaintext;
    @(posedge clk) disable iff (reset) crc_error |-> !plaintext_valid;
  endproperty
  a_crc_error_blocks_plaintext: assert property (p_crc_error_blocks_plaintext)
    else $error("ASSERTION FAILED: plaintext_valid while crc_error is asserted");

  property p_auth_error_blocks_plaintext;
    @(posedge clk) disable iff (reset) auth_error |-> !plaintext_valid;
  endproperty
  a_auth_error_blocks_plaintext: assert property (p_auth_error_blocks_plaintext)
    else $error("ASSERTION FAILED: plaintext_valid while auth_error is asserted");

  property p_valid_excludes_errors;
    @(posedge clk) disable iff (reset) plaintext_valid |-> (!crc_error && !auth_error);
  endproperty
  a_valid_excludes_errors: assert property (p_valid_excludes_errors)
    else $error("ASSERTION FAILED: plaintext_valid overlaps an error flag");

  property p_done_means_not_busy;
    @(posedge clk) disable iff (reset) tx_done |-> !busy;
  endproperty
  a_done_means_not_busy: assert property (p_done_means_not_busy)
    else $error("ASSERTION FAILED: tx_done asserted while busy");

  property p_invalid_plaintext_is_zero;
    @(posedge clk) disable iff (reset) !plaintext_valid |->
      (plaintext_out0 == 128'b0 && plaintext_out1 == 128'b0);
  endproperty
  a_invalid_plaintext_is_zero: assert property (p_invalid_plaintext_is_zero)
    else $error("ASSERTION FAILED: nonzero plaintext output while invalid");

  property p_reset_clears_plaintext;
    @(posedge clk) reset |=> (!plaintext_valid && plaintext_out0 == '0 && plaintext_out1 == '0);
  endproperty
  a_reset_clears_plaintext: assert property (p_reset_clears_plaintext)
    else $error("ASSERTION FAILED: reset did not clear plaintext outputs");
endinterface
