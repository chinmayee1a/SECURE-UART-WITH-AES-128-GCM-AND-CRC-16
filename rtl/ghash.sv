//==============================================================
// GHASH  --  digit-serial GF(2^128) multiply-accumulate
//==============================================================
//   y <- (y XOR block) * H      (GCM bit order, reduction R = E1 || 0^120)
//
// Architecture (changed from the earlier version):
//   The earlier version did the whole 128 x 128 multiply in one cycle
//   (about 0.6M area units in Genus). This version handles DIGIT bits of
//   the multiplier per clock, so one block takes 128/DIGIT cycles:
//
//     DIGIT = 8  -> 16 cycles per block   (default)
//     DIGIT = 16 ->  8 cycles per block
//     DIGIT = 128 -> 1 cycle (same as the old version)
//
//   Per cycle the logic is DIGIT conditional 128-bit XORs plus DIGIT
//   shift-and-reduce steps, so area and logic depth scale with DIGIT.
//   The algorithm is the same bit loop as before, split across cycles.
//
// Interface:
//   start  : one-cycle pulse, accepted when idle. Samples block_in.
//   first  : with start, begin a new hash (y treated as 0).
//   h      : must stay stable while busy.
//   done   : one-cycle pulse when y_out holds the new value.
//   y_out  : valid when not busy.
//==============================================================
module ghash #(
    parameter integer DIGIT = 8            // must divide 128
)(
    input  logic         clk,
    input  logic         rst_n,
    input  logic         start,
    input  logic         first,
    input  logic [127:0] h,
    input  logic [127:0] block_in,
    output logic [127:0] y_out,
    output logic         busy,
    output logic         done
);
    localparam integer       STEPS = 128 / DIGIT;
    localparam integer       CW    = (STEPS > 1) ? $clog2(STEPS) : 1;
    localparam logic [127:0] R     = 128'he1000000000000000000000000000000;

    // y_out doubles as the product accumulator z: it is cleared when a
    // block starts (after its old value has been captured into x_q).
    logic [127:0] x_q;      // multiplier bits still to process (MSB first)
    logic [127:0] v_q;      // H * alpha^k for the next bit
    logic [CW-1:0] cnt_q;

    logic [127:0] z_next, v_next;

    always_comb begin : digit_step
        logic [127:0] z, v;
        integer j;
        z = y_out;
        v = v_q;
        for (j = 0; j < DIGIT; j = j + 1) begin
            if (x_q[127-j])
                z = z ^ v;
            v = v[0] ? ((v >> 1) ^ R) : (v >> 1);
        end
        z_next = z;
        v_next = v;
    end

    // Datapath (no reset needed except y_out, which is a visible output)
    always_ff @(posedge clk) begin
        if (!busy && start) begin
            x_q <= first ? block_in : (y_out ^ block_in);
            v_q <= h;
        end
        else if (busy) begin
            x_q <= x_q << DIGIT;
            v_q <= v_next;
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            y_out <= 128'b0;
            busy  <= 1'b0;
            done  <= 1'b0;
            cnt_q <= '0;
        end
        else begin
            done <= 1'b0;
            if (!busy) begin
                if (start) begin
                    y_out <= 128'b0;     // z starts at 0
                    busy  <= 1'b1;
                    cnt_q <= '0;
                end
            end
            else begin
                y_out <= z_next;
                if (cnt_q == CW'(STEPS-1)) begin
                    busy <= 1'b0;
                    done <= 1'b1;
                end
                else begin
                    cnt_q <= cnt_q + 1'b1;
                end
            end
        end
    end
endmodule
