`timescale 1ns/1ps

// Deserializer for UART RX
// Shifts in data bits (LSB first, standard UART order) each time
// sample_pulse fires during the DATA state, building up the parallel
// byte. Also captures the parity bit separately when parity is enabled.
module deserializer #(
    parameter DATA_BITS = 8
)(
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   shift_en,      // pulse to shift in rx_bit (asserted during DATA state on sample_pulse)
    input  wire                   rx_bit,        // sampled line value to shift in
    input  wire                   load_parity,   // pulse to capture rx_bit as the parity bit instead of shifting
    input  wire                   clear,         // clear shift register at start of new frame
    output reg  [DATA_BITS-1:0]   data_out,      // accumulated parallel data
    output reg                    parity_bit     // captured parity bit
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_out   <= {DATA_BITS{1'b0}};
            parity_bit <= 1'b0;
        end else if (clear) begin
            data_out   <= {DATA_BITS{1'b0}};
            parity_bit <= 1'b0;
        end else if (load_parity) begin
            parity_bit <= rx_bit;
        end else if (shift_en) begin
            // LSB first: new bit enters at the top (MSB position),
            // shifting existing bits down - after DATA_BITS shifts,
            // the first bit received ends up in data_out[0] (LSB)
            data_out <= {rx_bit, data_out[DATA_BITS-1:1]};
        end
    end

endmodule