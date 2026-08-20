`timescale 1ns/1ps

// Top-level UART Receiver
// Implements the standard UART frame: 1 start bit (low), DATA_BITS data
// bits (LSB first), optional parity bit, 1 stop bit (high).
// Uses 16x oversampling (via baud_counter + sample_detector) to locate
// the middle of each bit period for reliable sampling.
module uart_rx #(
    parameter CLK_FREQ_HZ  = 50_000_000,
    parameter BAUD_RATE    = 115_200,
    parameter OVERSAMPLE   = 16,
    parameter DATA_BITS    = 8,
    parameter PARITY_TYPE  = "EVEN"    // "EVEN" or "ODD" - only used when parity_en = 1
)(
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   rx_line,       // asynchronous serial input
    input  wire                   parity_en,     // 1 = expect a parity bit in the frame

    output reg  [DATA_BITS-1:0]   rx_data,       // received parallel byte
    output reg                    rx_valid,      // 1-cycle pulse: frame received successfully
    output reg                    frame_error,   // 1-cycle pulse: stop bit not high (framing error)
    output reg                    parity_error   // 1-cycle pulse: parity mismatch
);

    // ------------------------------------------------------------
    // 2-flop synchronizer for the asynchronous serial input
    // ------------------------------------------------------------
    reg rx_sync_ff1, rx_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync_ff1 <= 1'b1;
            rx_sync     <= 1'b1;
        end else begin
            rx_sync_ff1 <= rx_line;
            rx_sync     <= rx_sync_ff1;
        end
    end

    // Falling-edge detector on the synchronized line (used only in IDLE to catch the start bit)
    reg rx_sync_prev;
    wire falling_edge = rx_sync_prev & ~rx_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) rx_sync_prev <= 1'b1;
        else        rx_sync_prev <= rx_sync;
    end

    // ------------------------------------------------------------
    // FSM states
    // ------------------------------------------------------------
    localparam S_IDLE   = 3'd0;
    localparam S_START  = 3'd1;
    localparam S_DATA   = 3'd2;
    localparam S_PARITY = 3'd3;
    localparam S_STOP   = 3'd4;

    reg [2:0] state;
    reg [3:0] bit_count;   // counts 0..DATA_BITS-1 during S_DATA

    // ------------------------------------------------------------
    // Sub-module control signals
    // ------------------------------------------------------------
    reg  baud_en;
    reg  start_bit_seen;
    wire tick;
    wire sample_pulse;

    reg  shift_en;
    reg  load_parity;
    reg  clear_shift;
    wire [DATA_BITS-1:0] deser_data;
    wire parity_bit_captured;

    baud_counter #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE(BAUD_RATE),
        .OVERSAMPLE(OVERSAMPLE)
    ) u_baud (
        .clk(clk),
        .rst_n(rst_n),
        .enable(baud_en),
        .tick(tick)
    );

    sample_detector #(
        .OVERSAMPLE(OVERSAMPLE)
    ) u_sampler (
        .clk(clk),
        .rst_n(rst_n),
        .tick(tick),
        .start_bit_seen(start_bit_seen),
        .bit_advance(1'b0),   // sample_detector free-runs every OVERSAMPLE ticks after start_bit_seen
        .sample_pulse(sample_pulse)
    );

    deserializer #(
        .DATA_BITS(DATA_BITS)
    ) u_deser (
        .clk(clk),
        .rst_n(rst_n),
        .shift_en(shift_en),
        .rx_bit(rx_sync),
        .load_parity(load_parity),
        .clear(clear_shift),
        .data_out(deser_data),
        .parity_bit(parity_bit_captured)
    );

    // ------------------------------------------------------------
    // Expected parity calculation (XOR of all data bits, adjusted for EVEN/ODD)
    // ------------------------------------------------------------
    wire calc_parity_xor = ^deser_data; // XOR-reduction: 1 if odd number of 1s in data
    wire expected_parity = (PARITY_TYPE == "EVEN") ? calc_parity_xor : ~calc_parity_xor;

    // ------------------------------------------------------------
    // Main FSM
    // ------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= S_IDLE;
            bit_count      <= 4'd0;
            baud_en        <= 1'b0;
            start_bit_seen <= 1'b0;
            shift_en       <= 1'b0;
            load_parity    <= 1'b0;
            clear_shift    <= 1'b0;
            rx_data        <= {DATA_BITS{1'b0}};
            rx_valid       <= 1'b0;
            frame_error    <= 1'b0;
            parity_error   <= 1'b0;
        end else begin
            // Default: these are 1-cycle pulses, deassert unless explicitly set below
            start_bit_seen <= 1'b0;
            shift_en       <= 1'b0;
            load_parity    <= 1'b0;
            clear_shift    <= 1'b0;
            rx_valid       <= 1'b0;
            frame_error    <= 1'b0;
            parity_error   <= 1'b0;

            case (state)

                S_IDLE: begin
                    baud_en <= 1'b0;
                    if (falling_edge) begin
                        // Start bit edge detected - begin timing and clear the shift register
                        baud_en        <= 1'b1;
                        start_bit_seen <= 1'b1;
                        clear_shift    <= 1'b1;
                        bit_count      <= 4'd0;
                        state          <= S_START;
                    end
                end

                S_START: begin
                    if (sample_pulse) begin
                        if (rx_sync == 1'b0) begin
                            // Confirmed valid start bit at mid-point - proceed to data bits
                            state <= S_DATA;
                        end else begin
                            // Line went back high before mid-point - was a glitch, not a real start bit
                            baud_en <= 1'b0;
                            state   <= S_IDLE;
                        end
                    end
                end

                S_DATA: begin
                    if (sample_pulse) begin
                        shift_en <= 1'b1;
                        if (bit_count == DATA_BITS - 1) begin
                            bit_count <= 4'd0;
                            state     <= parity_en ? S_PARITY : S_STOP;
                        end else begin
                            bit_count <= bit_count + 1'b1;
                        end
                    end
                end

                S_PARITY: begin
                    if (sample_pulse) begin
                        load_parity <= 1'b1;
                        state       <= S_STOP;
                    end
                end

                S_STOP: begin
                    if (sample_pulse) begin
                        baud_en <= 1'b0;
                        if (rx_sync == 1'b1) begin
                            // Valid stop bit
                            if (parity_en && (parity_bit_captured != expected_parity)) begin
                                parity_error <= 1'b1;
                                rx_valid     <= 1'b0;
                            end else begin
                                rx_data  <= deser_data;
                                rx_valid <= 1'b1;
                            end
                        end else begin
                            // Stop bit not high - framing error
                            frame_error <= 1'b1;
                            rx_valid    <= 1'b0;
                        end
                        state <= S_IDLE;
                    end
                end

                default: state <= S_IDLE;

            endcase
        end
    end

endmodule