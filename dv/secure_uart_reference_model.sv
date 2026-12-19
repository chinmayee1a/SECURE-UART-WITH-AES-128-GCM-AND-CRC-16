package secure_uart_reference_model_pkg;
  import secure_uart_math_pkg::*;
  import secure_uart_transaction_pkg::*;
  class secure_uart_reference_model;
    function new(); endfunction

    // CRC-16/CCITT-FALSE over packet bytes 0..76.
    function logic [15:0] packet_crc(input packet_t p);
      logic [15:0] c; int i;
      c = 16'hFFFF;
      for (i = 0; i <= 76; i++) c = ref_crc_byte(c, p[i]);
      return c;
    endfunction

    function void prepare(input secure_uart_transaction tr);
      int i;
      logic [15:0] crc;
      packet_t tmp;

      // ---------------- Transmit side: what the DUT must send ----------------
      ref_gcm_encrypt(tr.key, tr.iv, tr.aad, tr.plaintext0, tr.plaintext1,
                      tr.expected_c0, tr.expected_c1, tr.expected_tag);
      tr.expected_packet[0] = 8'hA5;
      for (i=0; i<12; i++) tr.expected_packet[1+i] = tr.iv[95-i*8 -: 8];
      for (i=0; i<16; i++) begin
        tr.expected_packet[13+i] = tr.aad[127-i*8 -: 8];
        tr.expected_packet[29+i] = tr.expected_c0[127-i*8 -: 8];
        tr.expected_packet[45+i] = tr.expected_c1[127-i*8 -: 8];
        tr.expected_packet[61+i] = tr.expected_tag[127-i*8 -: 8];
      end
      tr.expected_crc = packet_crc(tr.expected_packet);
      tr.expected_packet[77] = tr.expected_crc[15:8];
      tr.expected_packet[78] = tr.expected_crc[7:0];

      // ---------------- Channel: what the wire does to it ----------------
      for (i=0; i<79; i++) tr.chan_mask[i] = 8'h00;
      if (tr.fault_kind != FK_NONE) begin
        tr.chan_mask[tr.fault_byte] = tr.fault_bits;
        if (tr.fault_kind == FK_AUTH_TAMPER) begin
          // Attacker model: alter a protected byte and rewrite the CRC to match,
          // so only GCM authentication stands between the attacker and the plaintext.
          for (i=0; i<79; i++) tmp[i] = tr.expected_packet[i] ^ tr.chan_mask[i];
          crc = packet_crc(tmp);
          tr.chan_mask[77] = crc[15:8] ^ tr.expected_packet[77];
          tr.chan_mask[78] = crc[7:0]  ^ tr.expected_packet[78];
        end
      end
      for (i=0; i<79; i++) tr.wire_packet[i] = tr.expected_packet[i] ^ tr.chan_mask[i];
      tr.rx_packet = tr.wire_packet;

      // Legacy DUT-internal injection, which happens after the UART receiver.
      case (tr.fault_mode)
        2'd1: tr.rx_packet[29] = tr.rx_packet[29] ^ 8'h01;
        2'd3: tr.rx_packet[0]  = tr.rx_packet[0]  ^ 8'h01;
        2'd2: begin
          tr.rx_packet[61] = tr.rx_packet[61] ^ 8'h01;
          crc = packet_crc(tr.rx_packet);
          tr.rx_packet[77] = crc[15:8];
          tr.rx_packet[78] = crc[7:0];
        end
        default: ;
      endcase

      // ---------------- Receive side: what the DUT must decide ----------------
      predict_receiver(tr);
    endfunction

    // Independent prediction of the receiver verdict from the received bytes alone.
    function void predict_receiver(input secure_uart_transaction tr);
      int i; bit auth_ok;
      iv96_t r_iv; block128_t r_aad, r_c0, r_c1, r_tag, p0, p1;
      if ((tr.rx_packet[0] !== 8'hA5) ||
          (packet_crc(tr.rx_packet) !== {tr.rx_packet[77], tr.rx_packet[78]})) begin
        tr.exp_crc_error = 1; tr.exp_auth_error = 0; tr.exp_plaintext_valid = 0;
        tr.exp_p0 = '0; tr.exp_p1 = '0;
        return;
      end
      for (i=0; i<12; i++) r_iv[95-i*8 -: 8] = tr.rx_packet[1+i];
      for (i=0; i<16; i++) begin
        r_aad[127-i*8 -: 8] = tr.rx_packet[13+i];
        r_c0 [127-i*8 -: 8] = tr.rx_packet[29+i];
        r_c1 [127-i*8 -: 8] = tr.rx_packet[45+i];
        r_tag[127-i*8 -: 8] = tr.rx_packet[61+i];
      end
      ref_gcm_decrypt_check(tr.key, r_iv, r_aad, r_c0, r_c1, r_tag, auth_ok, p0, p1);
      tr.exp_crc_error       = 0;
      tr.exp_auth_error      = !auth_ok;
      tr.exp_plaintext_valid = auth_ok;
      tr.exp_p0 = auth_ok ? p0 : '0;
      tr.exp_p1 = auth_ok ? p1 : '0;
    endfunction
  endclass
endpackage
