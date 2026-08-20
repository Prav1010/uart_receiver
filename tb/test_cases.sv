`timescale 1ns/1ps

// Structured test cases for uart_rx_tb
// Each task sends one frame via the uart_tx_model and checks the DUT's
// response against the expected outcome. Included via `include so these
// tasks can directly access the testbench's local signals (rx_data,
// rx_valid, frame_error, parity_error, tests, errors, etc.)

task automatic test_normal_no_parity;
    input [7:0] data;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        uart_tx_send(data, 1'b0, 1'b1, 1'b0, 1'b0);
        wait_for_rx_response();
        if (rx_valid !== 1'b1 || rx_data !== data || frame_error !== 1'b0 || parity_error !== 1'b0) begin
            $display("FAIL: %0s - rx_valid=%b rx_data=%h (expected %h) frame_error=%b parity_error=%b",
                       test_name, rx_valid, rx_data, data, frame_error, parity_error);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - rx_data=%h", test_name, rx_data);
        end
    end
endtask

task automatic test_normal_with_parity;
    input [7:0] data;
    input parity_is_even;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        uart_tx_send(data, 1'b1, parity_is_even, 1'b0, 1'b0);
        wait_for_rx_response();
        if (rx_valid !== 1'b1 || rx_data !== data || frame_error !== 1'b0 || parity_error !== 1'b0) begin
            $display("FAIL: %0s - rx_valid=%b rx_data=%h (expected %h) frame_error=%b parity_error=%b",
                       test_name, rx_valid, rx_data, data, frame_error, parity_error);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - rx_data=%h", test_name, rx_data);
        end
    end
endtask

task automatic test_frame_error;
    input [7:0] data;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        uart_tx_send(data, 1'b0, 1'b1, 1'b1, 1'b0); // force_frame_error = 1
        wait_for_rx_response();
        if (frame_error !== 1'b1 || rx_valid !== 1'b0) begin
            $display("FAIL: %0s - frame_error=%b (expected 1), rx_valid=%b (expected 0)",
                       test_name, frame_error, rx_valid);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - frame_error correctly asserted", test_name);
        end
    end
endtask

task automatic test_parity_error;
    input [7:0] data;
    input parity_is_even;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        uart_tx_send(data, 1'b1, parity_is_even, 1'b0, 1'b1); // force_parity_error = 1
        wait_for_rx_response();
        if (parity_error !== 1'b1 || rx_valid !== 1'b0) begin
            $display("FAIL: %0s - parity_error=%b (expected 1), rx_valid=%b (expected 0)",
                       test_name, parity_error, rx_valid);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - parity_error correctly asserted", test_name);
        end
    end
endtask

// Waits for the DUT to signal completion of the current frame
// (any one of rx_valid, frame_error, or parity_error going high),
// with a timeout safety net in case something hangs.
task automatic wait_for_rx_response;
    integer timeout_count;
    begin
        timeout_count = 0;
        while (!rx_valid && !frame_error && !parity_error && timeout_count < 20000) begin
            @(posedge clk);
            timeout_count = timeout_count + 1;
        end
        if (timeout_count >= 20000) begin
            $display("WARNING: wait_for_rx_response timed out");
        end
        @(posedge clk); // one extra cycle so the pulse is visible to the check
    end
endtask