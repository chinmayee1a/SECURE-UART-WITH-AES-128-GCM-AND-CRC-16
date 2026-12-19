package secure_uart_driver_pkg;
  import secure_uart_transaction_pkg::*;
  class secure_uart_driver;
    virtual secure_uart_if vif;
    mailbox #(secure_uart_transaction) gen2drv;
    function new(virtual secure_uart_if vif_in, mailbox #(secure_uart_transaction) q);
      vif = vif_in; gen2drv = q;
    endfunction
    task run();
      secure_uart_transaction tr;
      forever begin
        gen2drv.get(tr);
        @(negedge vif.clk);
        while (vif.busy === 1'b1) @(negedge vif.clk);
        vif.key = tr.key; vif.iv = tr.iv; vif.aad_block = tr.aad;
        vif.plaintext0 = tr.plaintext0; vif.plaintext1 = tr.plaintext1;
        vif.fault_inject = tr.fault_mode; vif.tx_start = 1'b1;
        @(negedge vif.clk); vif.tx_start = 1'b0;
      end
    endtask
  endclass
endpackage
