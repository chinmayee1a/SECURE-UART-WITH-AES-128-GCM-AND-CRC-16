//==============================================================
// Secure UART top: AES-128-GCM + CRC-16/CCITT-FALSE + UART 8-N-1
//==============================================================
// Packet (79 bytes): A5 | IV(12) | AAD(16) | C1(16) | C2(16) | TAG(16) | CRC(2)
//
// PPA changes compared with the earlier version (same ports, same packet,
// same verdicts):
//   * No 79-byte packet[] array. Each TX byte is selected from the
//     registers that already hold it (IV/AAD input latches, GCM
//     ciphertext and tag outputs, running CRC).
//   * No 79-byte received[] array. RX bytes shift into one register that
//     keeps only the 76 bytes GCM needs (IV..TAG). The start marker and
//     CRC bytes are checked as they arrive and are not stored.
//   * CRC is computed on the fly, one byte per transmitted/received byte,
//     instead of 77-cycle CRC passes before TX and after RX.
//   * No copies of the received fields (gcm_rc0/rc1/rtag) and no top-level
//     copy of the plaintext: plaintext_out0/1 = GCM output gated by
//     plaintext_valid, so they are 0 whenever plaintext_valid is 0.
//   * Wide data registers have no reset; only control state is reset.
//   * Fault injection (verification only) is behind ENABLE_FAULT_INJECT.
//     Set it to 0 for production synthesis: the fault_inject port is then
//     ignored and all its logic is removed.
//==============================================================
module secure_uart_top #(
    parameter integer CLK_FREQ            = 1000,
    parameter integer BAUD_RATE           = 100,
    parameter bit     ENABLE_FAULT_INJECT = 1'b1,
    parameter integer GHASH_DIGIT         = 8
)(
    input  logic         clk,
    input  logic         reset,
    input  logic         tx_start,
    // Legacy verification fault injection (applied after UART RX inside the DUT):
    // 0=normal, 1=corrupt payload byte 29, 2=tamper tag byte 61 and repair CRC, 3=corrupt start marker.
    // Ignored when ENABLE_FAULT_INJECT = 0.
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
    localparam logic [7:0] START_MARKER = 8'hA5;

    typedef enum logic [3:0] {
        S_IDLE, S_GCM_ENC_START, S_GCM_ENC_WAIT,
        S_TX_REQUEST, S_TX_WAIT, S_RX_WAIT,
        S_GCM_DEC_START, S_GCM_DEC_WAIT, S_FINISH, S_ERROR
    } state_t;
    state_t state;

    // ---------------- CRC-16/CCITT-FALSE byte step ----------------
    function automatic logic [15:0] crc_update(input logic [15:0] crc_in, input logic [7:0] data);
        logic [15:0] c;
        integer k;
        begin
            c = crc_in;
            for (k = 0; k < 8; k = k + 1) begin
                if (c[15] ^ data[7-k]) c = {c[14:0], 1'b0} ^ 16'h1021;
                else                   c = {c[14:0], 1'b0};
            end
            crc_update = c;
        end
    endfunction

    // ---------------- registers ----------------
    // control (reset)
    logic        decrypt_mode, gcm_start, tx_valid;
    logic [6:0]  index;
    logic [1:0]  fault_mode_latched;
    logic        marker_ok;
    // data (no reset)
    logic [127:0] key_q, aad_q, pt0_q, pt1_q;
    logic [95:0]  iv_q;
    logic [15:0]  crc_tx, crc_rx;
    logic [7:0]   crc_rx_hi;
    logic [7:0]   tx_byte;
    logic [607:0] rx_fields;            // IV(96) | AAD(128) | C1(128) | C2(128) | TAG(128)

    // received fields (fixed positions after 76 shifts)
    logic [95:0]  rx_iv;
    logic [127:0] rx_aad, rx_c0, rx_c1, rx_tag;
    assign rx_iv  = rx_fields[607:512];
    assign rx_aad = rx_fields[511:384];
    assign rx_c0  = rx_fields[383:256];
    assign rx_c1  = rx_fields[255:128];
    assign rx_tag = rx_fields[127:0];

    // ---------------- GCM ----------------
    logic         gcm_done, auth_ok;
    logic [127:0] gcm_d0, gcm_d1, gcm_tag;

    aes_gcm_128_ext #(.GHASH_DIGIT(GHASH_DIGIT)) gcm_inst (
        .clk(clk), .reset(reset), .start(gcm_start), .decrypt_mode(decrypt_mode),
        .key(key_q),
        .iv(decrypt_mode ? rx_iv : iv_q),
        .aad_block(decrypt_mode ? rx_aad : aad_q),
        .plaintext0(pt0_q), .plaintext1(pt1_q),
        .received_ciphertext0(rx_c0), .received_ciphertext1(rx_c1), .received_tag(rx_tag),
        .data_out0(gcm_d0), .data_out1(gcm_d1), .tag(gcm_tag),
        .auth_ok(auth_ok), .done(gcm_done)
    );

    // Plaintext is only visible while plaintext_valid is set.
    assign plaintext_out0 = plaintext_valid ? gcm_d0 : 128'b0;
    assign plaintext_out1 = plaintext_valid ? gcm_d1 : 128'b0;

    // ---------------- UART ----------------
    logic [7:0] rx_byte;
    logic       tx_busy, rx_valid;

    uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) uart_tx_inst (
        .clk(clk), .reset(reset), .data_in(tx_byte), .data_valid(tx_valid), .tx(uart_tx_line), .busy(tx_busy)
    );
    uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) uart_rx_inst (
        .clk(clk), .reset(reset), .rx(uart_rx_line), .data_out(rx_byte), .data_valid(rx_valid)
    );

    // ---------------- TX byte selection (replaces packet[]) ----------------
    logic [7:0] tx_sel;
    always_comb begin
        if (index == 7'd0)
            tx_sel = START_MARKER;
        else if (index <= 7'd12)
            tx_sel = iv_q[95 - 8*(index - 7'd1) -: 8];
        else if (index <= 7'd28)
            tx_sel = aad_q[127 - 8*(index - 7'd13) -: 8];
        else if (index <= 7'd44)
            tx_sel = gcm_d0[127 - 8*(index - 7'd29) -: 8];
        else if (index <= 7'd60)
            tx_sel = gcm_d1[127 - 8*(index - 7'd45) -: 8];
        else if (index <= 7'd76)
            tx_sel = gcm_tag[127 - 8*(index - 7'd61) -: 8];
        else if (index == 7'd77)
            tx_sel = crc_tx[15:8];
        else
            tx_sel = crc_tx[7:0];
    end

    // ---------------- RX byte after verification fault injection ----------------
    logic [7:0] rx_eff;
    logic       fi_tag, crc_repair;
    always_comb begin
        rx_eff     = rx_byte;
        crc_repair = 1'b0;
        if (ENABLE_FAULT_INJECT) begin
            if ((fault_mode_latched == 2'd1 && index == 7'd29) ||
                (fault_mode_latched == 2'd2 && index == 7'd61) ||
                (fault_mode_latched == 2'd3 && index == 7'd0))
                rx_eff = rx_byte ^ 8'h01;
            // Mode 2 models an attacker who alters the tag and recomputes the CRC,
            // so the packet always reaches GCM authentication.
            crc_repair = (fault_mode_latched == 2'd2);
        end
    end

    // ---------------- datapath registers (no reset) ----------------
    always_ff @(posedge clk) begin
        if (state == S_IDLE && tx_start) begin
            key_q <= key; iv_q <= iv; aad_q <= aad_block;
            pt0_q <= plaintext0; pt1_q <= plaintext1;
        end
        if (state == S_GCM_ENC_WAIT && gcm_done) begin
            crc_tx <= 16'hFFFF;
            crc_rx <= 16'hFFFF;
        end
        if (state == S_TX_REQUEST && !tx_busy) begin
            tx_byte <= tx_sel;
            if (index <= 7'd76) crc_tx <= crc_update(crc_tx, tx_sel);
        end
        if (state == S_RX_WAIT && rx_valid) begin
            if (index <= 7'd76)
                crc_rx <= crc_update(crc_rx, rx_eff);
            if (index >= 7'd1 && index <= 7'd76)
                rx_fields <= {rx_fields[599:0], rx_eff};
            if (index == 7'd77)
                crc_rx_hi <= rx_eff;
        end
    end

    // ---------------- control ----------------
    always_ff @(posedge clk) begin
        if (reset) begin
            state              <= S_IDLE;
            busy               <= 1'b0;
            tx_done            <= 1'b0;
            plaintext_valid    <= 1'b0;
            crc_error          <= 1'b0;
            auth_error         <= 1'b0;
            gcm_start          <= 1'b0;
            decrypt_mode       <= 1'b0;
            tx_valid           <= 1'b0;
            index              <= 7'd0;
            fault_mode_latched <= 2'd0;
            marker_ok          <= 1'b0;
        end else begin
            gcm_start <= 1'b0;
            tx_valid  <= 1'b0;
            tx_done   <= 1'b0;
            case (state)
                S_IDLE: begin
                    busy       <= 1'b0;
                    crc_error  <= 1'b0;
                    auth_error <= 1'b0;
                    if (tx_start) begin
                        plaintext_valid    <= 1'b0;
                        busy               <= 1'b1;
                        fault_mode_latched <= ENABLE_FAULT_INJECT ? fault_inject : 2'd0;
                        decrypt_mode       <= 1'b0;
                        state              <= S_GCM_ENC_START;
                    end
                end
                S_GCM_ENC_START: begin gcm_start <= 1'b1; state <= S_GCM_ENC_WAIT; end
                S_GCM_ENC_WAIT: if (gcm_done) begin index <= 7'd0; state <= S_TX_REQUEST; end
                // Lock-step loopback: send one byte, wait until it is received.
                S_TX_REQUEST: if (!tx_busy) begin tx_valid <= 1'b1; state <= S_TX_WAIT; end
                S_TX_WAIT:    if (tx_busy) state <= S_RX_WAIT;
                S_RX_WAIT: begin
                    if (rx_valid) begin
                        if (index == 7'd0) marker_ok <= (rx_eff == START_MARKER);
                        if (index == 7'd78) begin
                            index <= 7'd0;
                            if (!marker_ok ||
                                (!crc_repair && ({crc_rx_hi, rx_eff} != crc_rx))) begin
                                crc_error <= 1'b1; auth_error <= 1'b0; state <= S_ERROR;
                            end else begin
                                decrypt_mode <= 1'b1; state <= S_GCM_DEC_START;
                            end
                        end else begin
                            index <= index + 7'd1;
                            state <= S_TX_REQUEST;
                        end
                    end
                end
                S_GCM_DEC_START: begin gcm_start <= 1'b1; state <= S_GCM_DEC_WAIT; end
                S_GCM_DEC_WAIT: if (gcm_done) begin
                    plaintext_valid <= auth_ok;
                    auth_error      <= !auth_ok;
                    state           <= S_FINISH;
                end
                S_FINISH: begin busy <= 1'b0; tx_done <= 1'b1; state <= S_IDLE; end
                S_ERROR:  begin plaintext_valid <= 1'b0; busy <= 1'b0; tx_done <= 1'b1; state <= S_IDLE; end
                default: state <= S_IDLE;
            endcase
        end
    end

    // ---------------- assertions ----------------
    property p_no_plaintext_without_valid;
        @(posedge clk) disable iff (reset) !plaintext_valid |-> (plaintext_out0 == 128'b0 && plaintext_out1 == 128'b0);
    endproperty
    assert property (p_no_plaintext_without_valid)
        else $error("Plaintext outputs nonzero while invalid");

    property p_crc_error_blocks_plaintext;
        @(posedge clk) disable iff (reset) crc_error |-> !plaintext_valid;
    endproperty
    assert property (p_crc_error_blocks_plaintext)
        else $error("Plaintext became valid despite CRC error");

    property p_auth_error_blocks_plaintext;
        @(posedge clk) disable iff (reset) auth_error |-> !plaintext_valid;
    endproperty
    assert property (p_auth_error_blocks_plaintext)
        else $error("Plaintext became valid despite GCM authentication error");

    property p_valid_excludes_errors;
        @(posedge clk) disable iff (reset) plaintext_valid |-> (!crc_error && !auth_error);
    endproperty
    assert property (p_valid_excludes_errors)
        else $error("Plaintext valid asserted while an error flag is active");

    property p_done_means_not_busy;
        @(posedge clk) disable iff (reset) tx_done |-> !busy;
    endproperty
    assert property (p_done_means_not_busy)
        else $error("tx_done asserted while controller is busy");

    cover property (@(posedge clk) disable iff (reset) plaintext_valid);
    cover property (@(posedge clk) disable iff (reset) crc_error && !plaintext_valid);
    cover property (@(posedge clk) disable iff (reset) auth_error && !plaintext_valid);
    cover property (@(posedge clk) disable iff (reset) tx_done && !busy);
endmodule
