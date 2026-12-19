//============================================================
// CRC-16 Module
// CRC-16/CCITT-FALSE
//
// Polynomial : 16'h1021
// Initial CRC: 16'hFFFF
//
// Data is processed one byte at a time.
// data_valid = 1 means data_in contains a valid byte.
// start      = 1 starts a new CRC calculation.
//============================================================

module crc16 (
    input  logic        clk,
    input  logic        reset,

    input  logic        start,
    input  logic        data_valid,
    input  logic [7:0]  data_in,

    output logic [15:0] crc_out
);

    logic [15:0] crc_next;

    integer i;

    //========================================================
    // Calculate CRC for the current input byte
    //========================================================

    always_comb begin

        crc_next = crc_out;

        for (i = 0; i < 8; i = i + 1) begin

            if (crc_next[15] ^ data_in[7-i]) begin

                crc_next = {crc_next[14:0], 1'b0}
                           ^ 16'h1021;

            end
            else begin

                crc_next = {crc_next[14:0], 1'b0};

            end

        end

    end

    //========================================================
    // CRC register
    //========================================================

    always_ff @(posedge clk) begin

        if (reset) begin

            crc_out <= 16'hFFFF;

        end
        else if (start) begin

            crc_out <= 16'hFFFF;

        end
        else if (data_valid) begin

            crc_out <= crc_next;

        end

    end

endmodule
