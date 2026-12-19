package secure_uart_monitor_pkg;
  class secure_uart_observation;
    logic [7:0] bytes [0:78];
    bit framing_error;
    bit aborted_by_reset;
    int unsigned observed_count;
    function new(); framing_error=0; aborted_by_reset=0; observed_count=0; endfunction
  endclass

  import secure_uart_transaction_pkg::*;
  class secure_uart_monitor;
    virtual secure_uart_if vif;
    mailbox #(secure_uart_observation) mon2sb;
    int unsigned clks_per_bit;
    bit watch_rx;   // 0: observe the DUT TX line, 1: observe the RX line after the channel
    function new(virtual secure_uart_if vif_in, mailbox #(secure_uart_observation) q,
                 int unsigned cpb=10, bit watch_rx_in=0);
      vif=vif_in; mon2sb=q; clks_per_bit=cpb; watch_rx=watch_rx_in;
    endfunction
    function logic line();
      return watch_rx ? vif.uart_rx_line : vif.uart_tx_line;
    endfunction
    task capture_one(output secure_uart_observation obs);
      logic [7:0] value; int n,b,k; bit aborted;
      obs = new(); aborted=0;
      for (n=0; n<79 && !aborted; n++) begin
        // After the first start edge, wait for the next byte's start level.
        // The RTL may insert idle-high gaps between UART bytes.
        if (n != 0) begin
          while (!aborted && line() !== 1'b0) begin
            @(posedge vif.clk);
            if (vif.reset) aborted=1;
          end
        end
        // Sample start bit near its center, then each data bit and the stop bit.
        for (k=0; k<(clks_per_bit/2) && !aborted; k++) begin
          @(posedge vif.clk); if (vif.reset) aborted=1;
        end
        if (!aborted) begin
          if (line() !== 1'b0) obs.framing_error=1;
          value='0;
          for (b=0; b<8 && !aborted; b++) begin
            for (k=0; k<clks_per_bit && !aborted; k++) begin
              @(posedge vif.clk); if (vif.reset) aborted=1;
            end
            if (!aborted) value[b]=line();
          end
          for (k=0; k<clks_per_bit && !aborted; k++) begin
            @(posedge vif.clk); if (vif.reset) aborted=1;
          end
          if (!aborted && line() !== 1'b1) obs.framing_error=1;
          if (!aborted) begin obs.bytes[n]=value; obs.observed_count++; end
        end
      end
      if (aborted) obs.aborted_by_reset=1;
    endtask
    task run();
      secure_uart_observation obs;
      forever begin
        if (watch_rx) @(negedge vif.uart_rx_line);
        else          @(negedge vif.uart_tx_line);
        if (!vif.reset) begin
          capture_one(obs);
          mon2sb.put(obs);
        end
      end
    endtask
  endclass
endpackage
