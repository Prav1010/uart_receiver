`timescale 1ns/1ps

// Structured test cases for uart_rx_tb
// Each task sends one frame via the uart_tx_model and checks the DUT's
// response against the expected outcome. Included via `include so these
// tasks can directly access the testbench's local signals (rx_data,
// rx_valid, frame_error, parity_error, tests, errors, clk, DATA_BITS, etc.)

reg                    captured_valid;
reg                    captured_frame_err;
reg                    captured_parity_err;
reg [DATA_BITS-1:0]    captured_data;

// Waits for the DUT to signal completion of the current frame
// (any one of rx_valid, frame_error, or parity_error going high),
// capturing all relevant signals at the instant the pulse is seen
// (since they are only asserted for a single clock cycle and would
// otherwise be gone by the time the calling task checks them).
task automatic wait_for_rx_response;
    integer timeout_count;
    begin
        timeout_count = 0;
        captured_valid      = 1'b0;
        captured_frame_err  = 1'b0;
        captured_parity_err = 1'b0;
        captured_data       = {DATA_BITS{1'b0}};
        forever begin
            @(posedge clk);
            #1;
            if (rx_valid || frame_error || parity_error) begin
                captured_valid      = rx_valid;
                captured_frame_err  = frame_error;
                captured_parity_err = parity_error;
                captured_data       = rx_data;
                disable wait_for_rx_response;
            end
            timeout_count = timeout_count + 1;
            if (timeout_count >= 100000) begin
                $display("WARNING: wait_for_rx_response timed out");
                disable wait_for_rx_response;
            end
        end
    end
endtask

task automatic test_normal_no_parity;
    input [7:0] data;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        fork
            uart_tx_send(data, 1'b0, 1'b1, 1'b0, 1'b0);
            wait_for_rx_response();
        join
        if (captured_valid !== 1'b1 || captured_data !== data || captured_frame_err !== 1'b0 || captured_parity_err !== 1'b0) begin
            $display("FAIL: %0s - rx_valid=%b rx_data=%h (expected %h) frame_error=%b parity_error=%b",
                       test_name, captured_valid, captured_data, data, captured_frame_err, captured_parity_err);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - rx_data=%h", test_name, captured_data);
        end
    end
endtask

task automatic test_normal_with_parity;
    input [7:0] data;
    input parity_is_even;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        fork
            uart_tx_send(data, 1'b1, parity_is_even, 1'b0, 1'b0);
            wait_for_rx_response();
        join
        if (captured_valid !== 1'b1 || captured_data !== data || captured_frame_err !== 1'b0 || captured_parity_err !== 1'b0) begin
            $display("FAIL: %0s - rx_valid=%b rx_data=%h (expected %h) frame_error=%b parity_error=%b",
                       test_name, captured_valid, captured_data, data, captured_frame_err, captured_parity_err);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - rx_data=%h", test_name, captured_data);
        end
    end
endtask

task automatic test_frame_error;
    input [7:0] data;
    input use_parity;
    input [255:0] test_name;
    begin
        tests = tests + 1;
        fork
         uart_tx_send(data, use_parity, 1'b1, 1'b1, 1'b0); // force_frame_error = 1
            wait_for_rx_response();
        join
        if (captured_frame_err !== 1'b1 || captured_valid !== 1'b0) begin
            $display("FAIL: %0s - frame_error=%b (expected 1), rx_valid=%b (expected 0)",
                       test_name, captured_frame_err, captured_valid);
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
        fork
            uart_tx_send(data, 1'b1, parity_is_even, 1'b0, 1'b1); // force_parity_error = 1
            wait_for_rx_response();
        join
        if (captured_parity_err !== 1'b1 || captured_valid !== 1'b0) begin
            $display("FAIL: %0s - parity_error=%b (expected 1), rx_valid=%b (expected 0)",
                       test_name, captured_parity_err, captured_valid);
            errors = errors + 1;
        end else begin
            $display("PASS: %0s - parity_error correctly asserted", test_name);
        end
    end
endtask