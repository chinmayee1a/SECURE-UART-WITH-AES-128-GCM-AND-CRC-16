package secure_uart_env_pkg;
  import secure_uart_transaction_pkg::*;
  import secure_uart_reference_model_pkg::*;
  import secure_uart_driver_pkg::*;
  import secure_uart_monitor_pkg::*;
  import secure_uart_channel_pkg::*;
  import secure_uart_scoreboard_pkg::*;
  class secure_uart_env;
    mailbox #(secure_uart_transaction) gen2drv;
    mailbox #(secure_uart_transaction) expected_q;
    mailbox #(secure_uart_transaction) chan_q;
    mailbox #(secure_uart_observation) mon2sb;
    mailbox #(secure_uart_observation) rxmon2sb;
    mailbox #(secure_uart_result) result_q;
    secure_uart_driver drv; secure_uart_monitor mon, rxmon; secure_uart_channel chan;
    secure_uart_reference_model ref_model; secure_uart_scoreboard sb;
    bit started;
    function new(virtual secure_uart_if vif);
      gen2drv=new(); expected_q=new(); chan_q=new(); mon2sb=new(); rxmon2sb=new(); result_q=new();
      drv=new(vif,gen2drv); mon=new(vif,mon2sb,10,0); rxmon=new(vif,rxmon2sb,10,1); chan=new(vif,chan_q,10);
      ref_model=new(); sb=new(vif,expected_q,mon2sb,rxmon2sb,result_q); started=0;
    endfunction
    task start();
      if (!started) begin
        started=1;
        fork drv.run(); mon.run(); rxmon.run(); chan.run(); sb.run(); join_none
      end
    endtask
    task enqueue(input secure_uart_transaction tr);
      ref_model.prepare(tr);
      $display("\n============================================================");
      $display("TEST %0d | scenario=%s | fault_mode=%0d", tr.transaction_id, tr.scenario_name(), tr.fault_mode);
      tr.print_inputs();
      $display("REFERENCE MODEL");
      $display("  Ciphertext 0 : %032h", tr.expected_c0);
      $display("  Ciphertext 1 : %032h", tr.expected_c1);
      $display("  GCM tag      : %032h", tr.expected_tag);
      $display("  CRC-16       : %04h", tr.expected_crc);
      $display("  Channel fault: %s", tr.fault_desc());
      $display("  Predicted RX : %s", tr.verdict_name());
      // The channel must hold its mask before the driver starts the packet.
      expected_q.put(tr); chan_q.put(tr); gen2drv.put(tr);
    endtask
    task get_result(output secure_uart_result r); result_q.get(r); endtask
    task execute(input secure_uart_transaction tr, output secure_uart_result r);
      enqueue(tr); get_result(r);
      if (r.fail_count==0) $display("TEST %0d RESULT: PASS", tr.transaction_id);
      else $display("TEST %0d RESULT: FAIL (%0d failed checks)", tr.transaction_id, r.fail_count);
    endtask
  endclass
endpackage
