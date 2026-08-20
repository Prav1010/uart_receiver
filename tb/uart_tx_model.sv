`timescale 1ns/1ps

// Behavioral UART transmitter model (testbench-only, not synthesizable)
// Drives a serial line the way a real UART transmitter would, given a
// bit period. Supports injecting frame errors (bad stop bit) and
// parity errors (wrong parity bit) for negative testing.
//
// Included via `include into the testbench so it can drive the
// testbench's local `tx_line` reg directly.

task automatic uart_tx_send;
    input [7:0] data;
    input       use_parity;
    input       parity_is_even;   // 1 = even parity, 0 = odd parity
    input       force_frame_error; // 1 = send a bad (low) stop bit
    input       force_parity_error; // 1 = deliberately invert the parity bit
    integer i;
    reg parity_calc;
    reg parity_to_send;
    begin
        parity_calc = ^data; // XOR reduction: 1 if odd number of 1s

        if (parity_is_even)
            parity_to_send = parity_calc;       // even parity: bit makes total 1s even
        else
            parity_to_send = ~parity_calc;      // odd parity: bit makes total 1s odd

        if (force_parity_error)
            parity_to_send = ~parity_to_send;   // deliberately corrupt it

        // Start bit
        tx_line = 1'b0;
        #(BIT_PERIOD);

        // Data bits, LSB first
        for (i = 0; i < 8; i = i + 1) begin
            tx_line = data[i];
            #(BIT_PERIOD);
        end

        // Parity bit (if enabled)
        if (use_parity) begin
            tx_line = parity_to_send;
            #(BIT_PERIOD);
        end

        // Stop bit (normally high; low if we're injecting a frame error)
        tx_line = force_frame_error ? 1'b0 : 1'b1;
        #(BIT_PERIOD);

        // Return line to idle
        tx_line = 1'b1;
    end
endtask