module tb_top;
  localparam integer CLK_FREQ=1000;
  localparam integer BAUD_RATE=100; // 10 clocks/bit keeps the serial monitor timing explicit.
  logic clk=0;
  always #5 clk=~clk;
  secure_uart_if sif(clk);

  secure_uart_top #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) dut (
    .clk(sif.clk), .reset(sif.reset), .tx_start(sif.tx_start), .fault_inject(sif.fault_inject),
    .key(sif.key), .iv(sif.iv), .aad_block(sif.aad_block),
    .plaintext0(sif.plaintext0), .plaintext1(sif.plaintext1),
    .busy(sif.busy), .tx_done(sif.tx_done), .plaintext_valid(sif.plaintext_valid),
    .plaintext_out0(sif.plaintext_out0), .plaintext_out1(sif.plaintext_out1),
    .crc_error(sif.crc_error), .auth_error(sif.auth_error), .uart_tx_line(sif.uart_tx_line),
    .uart_rx_line(sif.uart_rx_line)
  );

  import secure_uart_test_pkg::*;
  secure_uart_test test;
  initial begin
    test=new(sif);
    test.run();
    $finish;
  end
  initial begin
    #100000000;
    $fatal(1,"GLOBAL WATCHDOG TIMEOUT: regression did not finish");
  end
endmodule
