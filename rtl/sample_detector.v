`timescale 1ns/1ps

// Sample-point detector for UART RX
// Given a 16x-oversample tick, this module tracks position within the
// current bit period (0-15) and pulses `sample_pulse` at the midpoint
// (sample 7 of 0-15, i.e. as close to the center of the bit as the
// 16x grid allows) - the safest moment to read the line, farthest from
// both edges of the bit.
module sample_detector #(
    parameter OVERSAMPLE = 16
)(
    input  wire clk,
    input  wire rst_n,
    input  wire tick,          // 16x baud tick from baud_counter
    input  wire start_bit_seen, // pulses high for 1 clk when start bit edge is detected (from uart_rx FSM)
    input  wire bit_advance,    // pulses high to move to the next bit's timing window (from uart_rx FSM)
    output reg  sample_pulse    // pulses high for 1 clk at the mid-bit sample point
);

    localparam integer MID_SAMPLE = OVERSAMPLE / 2 - 1; // = 7 for OVERSAMPLE=16

    reg [4:0] sample_count; // counts 0..OVERSAMPLE-1 within current bit period

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_count <= 5'd0;
            sample_pulse <= 1'b0;
        end else if (start_bit_seen) begin
            // Restart the oversample count at the beginning of a new frame's start bit
            sample_count <= 5'd0;
            sample_pulse <= 1'b0;
        end else if (bit_advance) begin
            // Reset count at the start of each new bit's timing window
            sample_count <= 5'd0;
            sample_pulse <= 1'b0;
        end else if (tick) begin
            if (sample_count == MID_SAMPLE[4:0]) begin
                sample_pulse <= 1'b1;
                sample_count <= sample_count + 1'b1;
            end else begin
                sample_pulse <= 1'b0;
                if (sample_count == OVERSAMPLE - 1) begin
                    sample_count <= 5'd0;
                end else begin
                    sample_count <= sample_count + 1'b1;
                end
            end
        end else begin
            sample_pulse <= 1'b0;
        end
    end

endmodule