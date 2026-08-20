`timescale 1ns/1ps

// Baud rate tick generator
// Produces a single-cycle pulse (tick) at 16x the target baud rate,
// derived from the system clock. This is the shared timebase used by
// sample_detector to know when to sample the incoming serial line.
module baud_counter #(
    parameter CLK_FREQ_HZ = 50_000_000,  // system clock frequency
    parameter BAUD_RATE   = 115_200,     // target UART baud rate
    parameter OVERSAMPLE  = 16           // samples per bit period
)(
    input  wire clk,
    input  wire rst_n,
    input  wire enable,      // counter runs only while enable is high (allows resync on new frame)
    output reg  tick         // 1-cycle pulse at OVERSAMPLE x BAUD_RATE
);

    // Number of system clock cycles between each oversample tick
    localparam integer TICK_COUNT = CLK_FREQ_HZ / (BAUD_RATE * OVERSAMPLE);

    reg [31:0] count;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 32'd0;
            tick  <= 1'b0;
        end else if (!enable) begin
            count <= 32'd0;
            tick  <= 1'b0;
        end else if (count == TICK_COUNT - 1) begin
            count <= 32'd0;
            tick  <= 1'b1;
        end else begin
            count <= count + 1'b1;
            tick  <= 1'b0;
        end
    end

endmodule