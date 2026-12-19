//==============================================================
// AES-GCM-128 (fixed profile: 1 AAD block, 2 data blocks, 96-bit IV)
//==============================================================
// PPA-oriented structure:
//   * ONE iterative AES core (aes128_encrypt), used for four jobs in turn:
//       H = E(K,0) -> E(K,CTR1) -> E(K,CTR2) -> [GHASH] -> E(K,J0)
//   * ONE digit-serial GHASH unit (ghash), fed one block per handshake.
//   * No keystream, tag-mask or "work" copies: each AES result is used
//     the cycle it appears and folded straight into its final register.
//   * AES and GHASH inputs are selected by small muxes from a job/block
//     counter instead of 128-bit input registers.
//
// Registers kept: H (needed by GHASH for all four blocks), data_out0/1,
// tag, plus the AES core's state/key and GHASH's x/v/y.
//
// data_out0/1 meaning:
//   encrypt (decrypt_mode=0) : ciphertext blocks C1, C2
//   decrypt (decrypt_mode=1) : recovered plaintext, NOT yet authenticated.
//                              The caller must release it only if auth_ok.
//                              (secure_uart_top gates its outputs with
//                              plaintext_valid, which follows auth_ok.)
//
// Latency (DIGIT = 8): 4 AES jobs x 11 cycles + 4 GHASH blocks x 17 cycles
// + a few control cycles, roughly 115 cycles. One UART byte at any real
// baud rate takes far longer, so this is invisible at system level.
//==============================================================
module aes_gcm_128_ext #(
    parameter integer GHASH_DIGIT = 8
)(
    input  logic         clk,
    input  logic         reset,
    input  logic         start,
    input  logic         decrypt_mode,
    input  logic [127:0] key,
    input  logic [95:0]  iv,
    input  logic [127:0] aad_block,
    input  logic [127:0] plaintext0,
    input  logic [127:0] plaintext1,
    input  logic [127:0] received_ciphertext0,
    input  logic [127:0] received_ciphertext1,
    input  logic [127:0] received_tag,
    output logic [127:0] data_out0,
    output logic [127:0] data_out1,
    output logic [127:0] tag,
    output logic         auth_ok,
    output logic         done
);
    // len(A) = 128 bits, len(C) = 256 bits
    localparam logic [127:0] LENGTH_BLOCK = 128'h00000000000000800000000000000100;

    typedef enum logic [1:0] { S_IDLE, S_AES, S_GHASH } state_t;
    typedef enum logic [1:0] { J_H, J_CTR1, J_CTR2, J_J0 } job_t;

    state_t state;
    job_t   job;
    logic [1:0] blk;                    // GHASH block: 0 AAD, 1 C1, 2 C2, 3 lengths

    // ---------------- shared AES core ----------------
    logic         aes_start, aes_ready;
    logic [127:0] aes_pt, aes_ct;

    always_comb begin
        case (job)
            J_H:     aes_pt = 128'b0;
            J_CTR1:  aes_pt = {iv, 32'h00000002};
            J_CTR2:  aes_pt = {iv, 32'h00000003};
            default: aes_pt = {iv, 32'h00000001};     // J0
        endcase
    end

    aes128_encrypt aes_core (
        .clk(clk), .reset(reset), .start(aes_start),
        .plaintext(aes_pt), .key(key), .ciphertext(aes_ct), .ready(aes_ready)
    );

    // ---------------- GHASH ----------------
    logic         gh_start, gh_busy, gh_done;
    logic [127:0] gh_block, ghash_y, h_value;

    always_comb begin
        case (blk)
            2'd0:    gh_block = aad_block;
            2'd1:    gh_block = decrypt_mode ? received_ciphertext0 : data_out0;
            2'd2:    gh_block = decrypt_mode ? received_ciphertext1 : data_out1;
            default: gh_block = LENGTH_BLOCK;
        endcase
    end

    ghash #(.DIGIT(GHASH_DIGIT)) ghash_inst (
        .clk(clk), .rst_n(~reset), .start(gh_start), .first(blk == 2'd0),
        .h(h_value), .block_in(gh_block), .y_out(ghash_y),
        .busy(gh_busy), .done(gh_done)
    );

    // tag = E(K,J0) xor GHASH; computed the cycle the J0 job finishes
    logic [127:0] tag_calc;
    assign tag_calc = aes_ct ^ ghash_y;

    // ---------------- datapath registers (no reset) ----------------
    always_ff @(posedge clk) begin
        if (state == S_AES && aes_ready) begin
            case (job)
                J_H:    h_value   <= aes_ct;
                J_CTR1: data_out0 <= (decrypt_mode ? received_ciphertext0 : plaintext0) ^ aes_ct;
                J_CTR2: data_out1 <= (decrypt_mode ? received_ciphertext1 : plaintext1) ^ aes_ct;
                J_J0:   tag       <= tag_calc;
            endcase
        end
    end

    // ---------------- control ----------------
    always_ff @(posedge clk) begin
        if (reset) begin
            state     <= S_IDLE;
            job       <= J_H;
            blk       <= 2'd0;
            aes_start <= 1'b0;
            gh_start  <= 1'b0;
            auth_ok   <= 1'b0;
            done      <= 1'b0;
        end else begin
            aes_start <= 1'b0;
            gh_start  <= 1'b0;
            done      <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (start) begin
                        auth_ok   <= 1'b0;
                        job       <= J_H;
                        aes_start <= 1'b1;
                        state     <= S_AES;
                    end
                end
                S_AES: begin
                    if (aes_ready) begin
                        case (job)
                            J_H:    begin job <= J_CTR1; aes_start <= 1'b1; end
                            J_CTR1: begin job <= J_CTR2; aes_start <= 1'b1; end
                            J_CTR2: begin blk <= 2'd0;   gh_start  <= 1'b1; state <= S_GHASH; end
                            J_J0: begin
                                auth_ok <= decrypt_mode && (received_tag == tag_calc);
                                done    <= 1'b1;
                                state   <= S_IDLE;
                            end
                        endcase
                    end
                end
                S_GHASH: begin
                    if (gh_done) begin
                        if (blk == 2'd3) begin
                            job       <= J_J0;
                            aes_start <= 1'b1;
                            state     <= S_AES;
                        end else begin
                            blk      <= blk + 2'd1;
                            gh_start <= 1'b1;
                        end
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
