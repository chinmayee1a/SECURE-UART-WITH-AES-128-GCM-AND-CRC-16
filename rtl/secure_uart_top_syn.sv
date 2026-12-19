//==============================================================
// Synthesis wrapper: production configuration of secure_uart_top
//==============================================================
//   * ENABLE_FAULT_INJECT = 0 : verification fault injection removed
//     (the fault_inject port is kept but ignored).
//   * Real clock and baud rate, so the UART counters are sized correctly.
//   * GHASH_DIGIT = 8 : 16 cycles per GHASH block.
//
// Ports are identical to secure_uart_top, so constraints.sdc applies to
// either top. Not used in simulation (not in filelist.f).
//==============================================================
module secure_uart_top_syn (
    input  logic         clk,
    input  logic         reset,
    input  logic         tx_start,
    input  logic [1:0]   fault_inject,
    input  logic [127:0] key,
    input  logic [95:0]  iv,
    input  logic [127:0] aad_block,
    input  logic [127:0] plaintext0,
    input  logic [127:0] plaintext1,
    output logic         busy,
    output logic         tx_done,
    output logic         plaintext_valid,
    output logic [127:0] plaintext_out0,
    output logic [127:0] plaintext_out1,
    output logic         crc_error,
    output logic         auth_error,
    output logic         uart_tx_line,
    input  logic         uart_rx_line
);
    secure_uart_top #(
        .CLK_FREQ(100_000_000),
        .BAUD_RATE(115200),
        .ENABLE_FAULT_INJECT(1'b0),
        .GHASH_DIGIT(8)
    ) u_core (.*);
endmodule
