package secure_uart_test_pkg;
  import secure_uart_math_pkg::*;
  import secure_uart_transaction_pkg::*;
  import secure_uart_generator_pkg::*;
  import secure_uart_env_pkg::*;
  import secure_uart_scoreboard_pkg::*;
  class secure_uart_test;
    virtual secure_uart_if vif; secure_uart_env env; secure_uart_generator gen;
    int unsigned next_id; int unsigned case_passes, case_fails, random_count, fault_count;
    // Channel-fault results per [kind][field]: planned and passed.
    int unsigned fault_planned [0:2][0:7];
    int unsigned fault_passed  [0:2][0:7];
    function new(virtual secure_uart_if vif_in);
      vif=vif_in; env=new(vif); gen=new(); next_id=1; case_passes=0; case_fails=0; random_count=10; fault_count=20;
      void'($value$plusargs("RANDOM_COUNT=%d",random_count));
      void'($value$plusargs("FAULT_COUNT=%d",fault_count));
      foreach (fault_planned[k,f]) begin fault_planned[k][f]=0; fault_passed[k][f]=0; end
    endfunction
    task reset_dut();
      @(negedge vif.clk); vif.reset=1; vif.tx_start=0; vif.fault_inject=0;
      vif.key='0; vif.iv='0; vif.aad_block='0; vif.plaintext0='0; vif.plaintext1='0;
      repeat(5) @(negedge vif.clk); vif.reset=0; repeat(3) @(negedge vif.clk);
    endtask
    task count_case(input bit ok, input string name);
      if (ok) begin case_passes++; $display("[CASE PASS] %s", name); end
      else begin case_fails++; $display("[CASE FAIL] %s", name); end
    endtask
    task run_one(input secure_uart_transaction tr);
      secure_uart_result r;
      env.execute(tr,r); count_case(r.fail_count==0, $sformatf("transaction %0d",tr.transaction_id));
      if (tr.fault_kind != FK_NONE) begin
        fault_planned[int'(tr.fault_kind)][int'(tr.fault_field)]++;
        if (r.fail_count==0) fault_passed[int'(tr.fault_kind)][int'(tr.fault_field)]++;
      end
    endtask
    function void print_fault_summary();
      int f;
      $display("\nCHANNEL FAULT SUMMARY (passed/planned)");
      $display("  Field     CRC_ERR     AUTH_TAMPER");
      for (f=int'(FF_MARKER); f<=int'(FF_CRC); f++)
      begin
        string name, c1, c2;
        name = field_name(fault_field_t'(f));
        while (name.len() < 8) name = {name, " "};
        c1 = $sformatf("%0d/%0d", fault_passed[1][f], fault_planned[1][f]);
        while (c1.len() < 10) c1 = {c1, " "};
        if (f >= int'(FF_IV) && f <= int'(FF_TAG))
          c2 = $sformatf("%0d/%0d", fault_passed[2][f], fault_planned[2][f]);
        else
          c2 = "n/a";
        $display("  %s  %s  %s", name, c1, c2);
      end
    endfunction
    task run();
      secure_uart_transaction tr; secure_uart_result r;
      block128_t aes_out, gcm_c, gcm_tag; bit aes_kat_ok, gcm_kat_ok; int i;
      env.start(); reset_dut();
      $display("============================================================");
      $display("SECURE UART CLASS-BASED SELF-CHECKING REGRESSION");
      $display("Random valid transactions=%0d | random channel faults=%0d | UART waveform monitor | no UVM",random_count,fault_count);
      $display("Mailboxes + class handles + virtual interface + interface assertions");
      $display("============================================================");

      // Case 1: standard AES-128 known-answer test.
      aes_out=ref_aes128(128'h00112233445566778899aabbccddeeff,128'h000102030405060708090a0b0c0d0e0f);
      aes_kat_ok=(aes_out===128'h69c4e0d86a7b0430d8cdb78070b4c55a);
      if (aes_kat_ok) $display("[KAT PASS] AES-128 standard known-answer vector");
      else $display("[KAT FAIL] AES-128 expected=69c4e0d86a7b0430d8cdb78070b4c55a observed=%032h",aes_out);
      // Standard NIST GCM vector: all-zero key, 96-bit IV, one zero plaintext block, no AAD.
      ref_gcm_nist_oneblock(128'b0,96'b0,128'b0,gcm_c,gcm_tag);
      gcm_kat_ok=(gcm_c===128'h0388dace60b6a392f328c2b971b2fe78 &&
                  gcm_tag===128'hab6e47d42cec13bdf53a67b21257bddf);
      if (gcm_kat_ok) $display("[KAT PASS] AES-GCM standard NIST known-answer vector");
      else $display("[KAT FAIL] AES-GCM expected C=0388dace60b6a392f328c2b971b2fe78 TAG=ab6e47d42cec13bdf53a67b21257bddf observed C=%032h TAG=%032h",gcm_c,gcm_tag);
      count_case(aes_kat_ok && gcm_kat_ok,"AES-128 and AES-GCM known-answer checks");

      // Three reproducible directed valid transactions with distinct IVs.
      for (i=0;i<3;i++) begin
        tr=new(); tr.transaction_id=next_id++; tr.scenario=SC_VALID; tr.fault_mode=0;
        case(i)
          0: begin tr.key=128'h000102030405060708090a0b0c0d0e0f; tr.iv=96'h001122334455667788990001; tr.aad=128'hfeedfacedeadbeeffeedfacedeadbeef; tr.plaintext0=128'h00112233445566778899aabbccddeeff; tr.plaintext1=128'hffeeddccbbaa99887766554433221100; end
          1: begin tr.key=128'h2b7e151628aed2a6abf7158809cf4f3c; tr.iv=96'h001122334455667788990002; tr.aad=128'h000102030405060708090a0b0c0d0e0f; tr.plaintext0=128'h6bc1bee22e409f96e93d7e117393172a; tr.plaintext1=128'hae2d8a571e03ac9c9eb76fac45af8e51; end
          default: begin tr.key=128'h603deb1015ca71be2b73aef0857d7781; tr.iv=96'h001122334455667788990003; tr.aad=128'h0f0e0d0c0b0a09080706050403020100; tr.plaintext0=128'h00000000000000000000000000000000; tr.plaintext1=128'hffffffffffffffffffffffffffffffff; end
        endcase
        run_one(tr);
      end

      // Ten constrained-random valid transactions.
      for (i=0;i<random_count;i++) begin tr=gen.make(next_id++,SC_VALID,2'd0); run_one(tr); end

      // Four legacy negative transactions using the DUT-internal fault_inject hook (modes 1/2/3);
      // repeat payload corruption with a second vector because there is no CRC-byte-only mode.
      tr=gen.make(next_id++,SC_PAYLOAD_CRC,2'd1); run_one(tr);
      tr=gen.make(next_id++,SC_TAG_TAMPER,2'd2); run_one(tr);
      tr=gen.make(next_id++,SC_BAD_MARKER,2'd3); run_one(tr);
      tr=gen.make(next_id++,SC_PAYLOAD_CRC,2'd1); run_one(tr);

      // Channel faults injected on the serial wire by the testbench.
      // (a) Directed sweep: one CRC-detectable fault in every packet field.
      for (i=int'(FF_MARKER); i<=int'(FF_CRC); i++) begin
        tr=gen.make_channel_fault(next_id++,FK_CRC_ERR,fault_field_t'(i)); run_one(tr);
      end
      // (b) Directed sweep: tamper every authenticated field and repair the CRC,
      //     so the packet passes CRC and only GCM authentication can reject it.
      for (i=int'(FF_IV); i<=int'(FF_TAG); i++) begin
        tr=gen.make_channel_fault(next_id++,FK_AUTH_TAMPER,fault_field_t'(i)); run_one(tr);
      end
      // (c) Random channel faults: random kind, field, byte and bit pattern.
      for (i=0;i<fault_count;i++) begin tr=gen.make_random_channel_fault(next_id++); run_one(tr); end

      // A clean packet straight after the faults proves the receiver recovers.
      tr=gen.make(next_id++,SC_VALID,2'd0); run_one(tr);

      // Reset during actual serial transmission. Monitor reports an aborted observation.
      tr=gen.make(next_id++,SC_RESET_ABORT,2'd0);
      env.enqueue(tr);
      @(negedge vif.uart_tx_line); repeat(20) @(negedge vif.clk);
      vif.reset=1; vif.tx_start=0; repeat(5) @(negedge vif.clk); vif.reset=0; repeat(3) @(negedge vif.clk);
      env.get_result(r);
      if (r.fail_count==0) count_case(1,"reset aborts active serial transaction and clears outputs");
      else count_case(0,"reset aborts active serial transaction and clears outputs");

      // Recovery transaction after reset.
      tr=gen.make(next_id++,SC_VALID,2'd0); run_one(tr);

      // Two consecutive valid transactions with no extra software delay.
      tr=gen.make(next_id++,SC_VALID,2'd0); run_one(tr);
      tr=gen.make(next_id++,SC_VALID,2'd0); run_one(tr);

      $display("\n============================================================");
      $display("FINAL REGRESSION SUMMARY");
      $display("Cases passed : %0d",case_passes);
      $display("Cases failed : %0d",case_fails);
      $display("Scoreboard checks passed : %0d",env.sb.total_passes);
      $display("Scoreboard checks failed : %0d",env.sb.total_fails);
      $display("Channel data bits flipped: %0d",env.chan.bits_flipped);
      print_fault_summary();
      if (case_fails==0 && env.sb.total_fails==0) $display("OVERALL RESULT: PASS");
      else $display("OVERALL RESULT: FAIL");
      $display("============================================================");
      if (case_fails!=0 || env.sb.total_fails!=0) $fatal(1,"Regression failed");
    endtask
  endclass
endpackage
