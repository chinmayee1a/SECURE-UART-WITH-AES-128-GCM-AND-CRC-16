//==============================================================
// UART 8-N-1, LSB first
//==============================================================
// Changes for PPA / robustness:
//   * Baud counters are sized with $clog2 from CLK_FREQ/BAUD_RATE, so they
//     are exactly as wide as needed (4 bits at 10 clocks/bit, 10 bits at
//     100 MHz / 115200).
//   * uart_rx passes the asynchronous rx pin through a 2-flop synchronizer
//     before the state machine uses it (prevents metastability). The
//     synchronizer delays the line by 2 clocks, but every decision is
//     delayed equally, so the sampling point inside each bit is unchanged.
//   * Shift/data registers carry no reset; only state, counters and the
//     visible outputs are reset.
//==============================================================

//uart tx
module uart_tx #(
    parameter integer CLK_FREQ  = 50_000_000,
    parameter integer BAUD_RATE = 115200
)(
    input  logic       clk,
    input  logic       reset,
    input  logic [7:0] data_in,
    input  logic       data_valid,
    output logic       tx,
    output logic       busy
);

    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    localparam integer CW = (CLKS_PER_BIT > 1) ? $clog2(CLKS_PER_BIT) : 1;
    localparam logic [CW-1:0] LAST = CW'(CLKS_PER_BIT - 1);

    typedef enum logic [1:0] {
        IDLE  = 2'd0,
        START = 2'd1,
        DATA  = 2'd2,
        STOP  = 2'd3
    } tx_state_t;

    tx_state_t      state;
    logic [CW-1:0]  clk_count;
    logic [2:0]     bit_index;
    logic [7:0]     data_reg;

    // data register: loaded on request, no reset needed
    always_ff @(posedge clk)
        if (state == IDLE && data_valid) data_reg <= data_in;

    always_ff @(posedge clk) begin
        if (reset) begin
            state     <= IDLE;
            clk_count <= '0;
            bit_index <= 3'd0;
            tx        <= 1'b1;
            busy      <= 1'b0;
        end
        else begin
            case (state)
                IDLE: begin
                    tx        <= 1'b1;
                    busy      <= 1'b0;
                    clk_count <= '0;
                    bit_index <= 3'd0;
                    if (data_valid) begin
                        busy  <= 1'b1;
                        tx    <= 1'b0;
                        state <= START;
                    end
                end

                START: begin
                    tx <= 1'b0;
                    if (clk_count == LAST) begin
                        clk_count <= '0;
                        state     <= DATA;
                    end
                    else clk_count <= clk_count + 1'b1;
                end

                DATA: begin
                    tx <= data_reg[bit_index];
                    if (clk_count == LAST) begin
                        clk_count <= '0;
                        if (bit_index == 3'd7) state     <= STOP;
                        else                   bit_index <= bit_index + 3'd1;
                    end
                    else clk_count <= clk_count + 1'b1;
                end

                STOP: begin
                    tx <= 1'b1;
                    if (clk_count == LAST) begin
                        clk_count <= '0;
                        busy      <= 1'b0;
                        state     <= IDLE;
                    end
                    else clk_count <= clk_count + 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end

    // Assertions
    property p_idle_tx_high;
        @(posedge clk) disable iff (reset) (state == IDLE) |-> (tx == 1'b1);
    endproperty
    assert property (p_idle_tx_high) else $error("TX: tx not high in IDLE");
endmodule


//uart_rx
module uart_rx #(
    parameter integer CLK_FREQ  = 50_000_000,
    parameter integer BAUD_RATE = 115200
)(
    input  logic       clk,
    input  logic       reset,
    input  logic       rx,
    output logic [7:0] data_out,
    output logic       data_valid
);

    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    localparam integer HALF_BIT     = CLKS_PER_BIT / 2;
    localparam integer CW = (CLKS_PER_BIT > 1) ? $clog2(CLKS_PER_BIT) : 1;
    localparam logic [CW-1:0] LAST      = CW'(CLKS_PER_BIT - 1);
    localparam logic [CW-1:0] HALF_LAST = CW'(HALF_BIT - 1);

    typedef enum logic [1:0] {
        IDLE  = 2'd0,
        START = 2'd1,
        DATA  = 2'd2,
        STOP  = 2'd3
    } rx_state_t;

    rx_state_t      state;
    logic [CW-1:0]  clk_count;
    logic [2:0]     bit_index;
    logic [7:0]     data_reg;

    // 2-flop synchronizer on the asynchronous serial input (idle = 1)
    logic rx_meta, rx_s;
    always_ff @(posedge clk) begin
        if (reset) begin
            rx_meta <= 1'b1;
            rx_s    <= 1'b1;
        end
        else begin
            rx_meta <= rx;
            rx_s    <= rx_meta;
        end
    end

    // data shift register: no reset needed
    always_ff @(posedge clk)
        if (state == DATA && clk_count == LAST) data_reg[bit_index] <= rx_s;

    always_ff @(posedge clk) begin
        if (reset) begin
            state      <= IDLE;
            clk_count  <= '0;
            bit_index  <= 3'd0;
            data_out   <= 8'h00;
            data_valid <= 1'b0;
        end
        else begin
            data_valid <= 1'b0;
            case (state)
                IDLE: begin
                    clk_count <= '0;
                    bit_index <= 3'd0;
                    if (rx_s == 1'b0) state <= START;
                end

                START: begin
                    if (clk_count == HALF_LAST) begin
                        clk_count <= '0;
                        // glitch filter: start bit must still be low mid-bit
                        if (rx_s == 1'b0) state <= DATA;
                        else              state <= IDLE;
                    end
                    else clk_count <= clk_count + 1'b1;
                end

                DATA: begin
                    if (clk_count == LAST) begin
                        clk_count <= '0;
                        if (bit_index == 3'd7) state     <= STOP;
                        else                   bit_index <= bit_index + 3'd1;
                    end
                    else clk_count <= clk_count + 1'b1;
                end

                STOP: begin
                    if (clk_count == LAST) begin
                        clk_count  <= '0;
                        data_out   <= data_reg;
                        data_valid <= 1'b1;
                        state      <= IDLE;
                    end
                    else clk_count <= clk_count + 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end

    // Assertions
    property p_rx_valid_pulse;
        @(posedge clk) disable iff (reset) data_valid |=> !data_valid;
    endproperty
    assert property (p_rx_valid_pulse) else $error("RX: data_valid was not a one-cycle pulse");

    property p_start_glitch_filter;
        @(posedge clk) disable iff (reset)
        (state == START && clk_count == HALF_LAST && rx_s == 1'b1) |=> (state == IDLE);
    endproperty
    assert property (p_start_glitch_filter) else $error("RX: Glitch filter failed to return to IDLE");
endmodule

//uart_loopback
module uart_loopback #(
    parameter integer CLK_FREQ = 50_000_000,
    parameter integer BAUD_RATE = 115200
)(
    input  logic       clk,
    input  logic       reset,
    input  logic [7:0] tx_data,
    input  logic       tx_valid,
    output logic [7:0] rx_data,
    output logic       rx_valid,
    output logic       tx,
    output logic       tx_busy
);
    uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) u_tx (
        .clk(clk), .reset(reset), .data_in(tx_data), .data_valid(tx_valid),
        .tx(tx), .busy(tx_busy)
    );
    // TX output is directly connected to RX input.
    uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) u_rx (
        .clk(clk), .reset(reset), .rx(tx), .data_out(rx_data), .data_valid(rx_valid)
    );
endmodule
