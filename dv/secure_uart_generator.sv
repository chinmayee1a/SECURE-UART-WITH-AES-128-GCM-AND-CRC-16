package secure_uart_generator_pkg;
  import secure_uart_transaction_pkg::*;
  class secure_uart_generator;
    function new(); endfunction

    function secure_uart_transaction make(input int unsigned id, input scenario_t sc, input logic [1:0] fault_mode);
      secure_uart_transaction tr = new();
      tr.transaction_id = id; tr.scenario = sc; tr.fault_mode = fault_mode;
      if (!tr.randomize()) $fatal(1, "Transaction randomization failed for ID %0d", id);
      // Deterministic unique IV sequence for repeatability; never rely on random IV uniqueness.
      tr.iv = 96'h001122334455667788990000 + id;
      return tr;
    endfunction

    // Channel fault on a chosen field: a random byte inside the field and a random
    // non-zero XOR pattern (1 to 8 bits). A burst confined to one byte is always
    // detected by CRC-16/CCITT, so FK_CRC_ERR faults are guaranteed to be detectable.
    function secure_uart_transaction make_channel_fault(input int unsigned id,
                                                        input fault_kind_t kind,
                                                        input fault_field_t field);
      secure_uart_transaction tr = make(id, SC_CHAN_FAULT, 2'd0);
      tr.fault_kind  = kind;
      tr.fault_field = field;
      tr.fault_byte  = $urandom_range(field_hi(field), field_lo(field));
      tr.fault_bits  = 8'($urandom_range(255, 1));
      return tr;
    endfunction

    // Fully random channel fault. AUTH_TAMPER is restricted to IV..TAG, because the
    // start marker is checked directly and the CRC bytes are what gets repaired.
    function secure_uart_transaction make_random_channel_fault(input int unsigned id);
      fault_kind_t  kind;
      fault_field_t field;
      if ($urandom_range(1, 0) == 0) begin
        kind  = FK_CRC_ERR;
        field = fault_field_t'($urandom_range(int'(FF_CRC), int'(FF_MARKER)));
      end else begin
        kind  = FK_AUTH_TAMPER;
        field = fault_field_t'($urandom_range(int'(FF_TAG), int'(FF_IV)));
      end
      return make_channel_fault(id, kind, field);
    endfunction
  endclass
endpackage
