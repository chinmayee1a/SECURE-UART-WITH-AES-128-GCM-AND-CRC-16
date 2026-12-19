package secure_uart_transaction_pkg;
  import secure_uart_math_pkg::*;

  typedef enum int {SC_VALID=0, SC_PAYLOAD_CRC=1, SC_TAG_TAMPER=2, SC_BAD_MARKER=3,
                    SC_RESET_ABORT=4, SC_CHAN_FAULT=5} scenario_t;

  // Channel (on-the-wire) fault kinds.
  //   FK_CRC_ERR     : flip bits in one byte; CRC/marker check must reject the packet.
  //   FK_AUTH_TAMPER : flip bits in one byte of IV/AAD/C0/C1/TAG and also rewrite the
  //                    CRC bytes so the CRC is valid; GCM authentication must reject it.
  typedef enum int {FK_NONE=0, FK_CRC_ERR=1, FK_AUTH_TAMPER=2} fault_kind_t;

  // Packet fields that a channel fault can target.
  typedef enum int {FF_NONE=0, FF_MARKER=1, FF_IV=2, FF_AAD=3, FF_CT0=4,
                    FF_CT1=5, FF_TAG=6, FF_CRC=7} fault_field_t;

  typedef logic [7:0] packet_t [0:78];

  // First and last packet byte index of each field.
  function automatic int unsigned field_lo(input fault_field_t f);
    case (f)
      FF_MARKER: field_lo = 0;   FF_IV:  field_lo = 1;   FF_AAD: field_lo = 13;
      FF_CT0:    field_lo = 29;  FF_CT1: field_lo = 45;  FF_TAG: field_lo = 61;
      FF_CRC:    field_lo = 77;  default: field_lo = 0;
    endcase
  endfunction

  function automatic int unsigned field_hi(input fault_field_t f);
    case (f)
      FF_MARKER: field_hi = 0;   FF_IV:  field_hi = 12;  FF_AAD: field_hi = 28;
      FF_CT0:    field_hi = 44;  FF_CT1: field_hi = 60;  FF_TAG: field_hi = 76;
      FF_CRC:    field_hi = 78;  default: field_hi = 0;
    endcase
  endfunction

  function automatic string field_name(input fault_field_t f);
    case (f)
      FF_MARKER: field_name = "MARKER"; FF_IV:  field_name = "IV";   FF_AAD: field_name = "AAD";
      FF_CT0:    field_name = "CT0";    FF_CT1: field_name = "CT1";  FF_TAG: field_name = "TAG";
      FF_CRC:    field_name = "CRC";    default: field_name = "NONE";
    endcase
  endfunction

  function automatic string kind_name(input fault_kind_t k);
    case (k)
      FK_CRC_ERR:     kind_name = "CRC_ERR";
      FK_AUTH_TAMPER: kind_name = "AUTH_TAMPER";
      default:        kind_name = "NONE";
    endcase
  endfunction

  class secure_uart_transaction;
    rand bit [127:0] key, aad, plaintext0, plaintext1;
    rand bit [95:0] iv;
    scenario_t scenario;
    int unsigned transaction_id;
    logic [1:0] fault_mode;              // legacy DUT-internal fault_inject value

    // Channel fault specification (chosen by the generator).
    fault_kind_t  fault_kind;
    fault_field_t fault_field;
    int unsigned  fault_byte;
    logic [7:0]   fault_bits;

    // Filled by the reference model.
    block128_t expected_c0, expected_c1, expected_tag;
    logic [15:0] expected_crc;
    packet_t expected_packet;            // what the DUT must transmit
    packet_t chan_mask;                  // per-byte XOR applied on the wire by the channel
    packet_t wire_packet;                // what appears on the RX line after the channel
    packet_t rx_packet;                  // what the DUT receiver ends up holding
    bit exp_crc_error, exp_auth_error, exp_plaintext_valid;
    block128_t exp_p0, exp_p1;

    constraint c_nonzero_iv { iv != 96'b0; }

    function new();
      int i;
      scenario = SC_VALID; transaction_id = 0; fault_mode = 2'd0;
      fault_kind = FK_NONE; fault_field = FF_NONE; fault_byte = 0; fault_bits = 8'h00;
      for (i = 0; i < 79; i++) chan_mask[i] = 8'h00;
    endfunction

    function string scenario_name();
      case (scenario)
        SC_VALID:       scenario_name = "VALID";
        SC_PAYLOAD_CRC: scenario_name = "PAYLOAD_CRC";
        SC_TAG_TAMPER:  scenario_name = "TAG_TAMPER";
        SC_BAD_MARKER:  scenario_name = "BAD_MARKER";
        SC_RESET_ABORT: scenario_name = "RESET_ABORT";
        SC_CHAN_FAULT:  scenario_name = "CHANNEL_FAULT";
        default:        scenario_name = "UNKNOWN";
      endcase
    endfunction

    function string fault_desc();
      if (fault_kind == FK_NONE) fault_desc = "none";
      else fault_desc = $sformatf("%s on %s byte %0d, xor=%02h%s", kind_name(fault_kind),
                                  field_name(fault_field), fault_byte, fault_bits,
                                  (fault_kind == FK_AUTH_TAMPER) ? " + CRC repaired" : "");
    endfunction

    function string verdict_name();
      if (exp_crc_error)       verdict_name = "REJECT (CRC/marker)";
      else if (exp_auth_error) verdict_name = "REJECT (GCM authentication)";
      else                     verdict_name = "ACCEPT";
    endfunction

    function void print_inputs();
      $display("  Key          : %032h", key);
      $display("  IV           : %024h", iv);
      $display("  AAD          : %032h", aad);
      $display("  Plaintext 0  : %032h", plaintext0);
      $display("  Plaintext 1  : %032h", plaintext1);
    endfunction
  endclass
endpackage
