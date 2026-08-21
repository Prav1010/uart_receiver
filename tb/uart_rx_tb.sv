`timescale 1ns/1ps

module uart_rx_tb;

    parameter CLK_FREQ_HZ = 50_000_000;
    parameter BAUD_RATE   = 115_200;
    parameter OVERSAMPLE  = 16;
    parameter DATA_BITS   = 8;

    // Bit period in ns, used by uart_tx_model to time each bit
    parameter real BIT_PERIOD = 1_000_000_000.0 / BAUD_RATE;

    reg clk;
    reg rst_n;
    reg tx_line;      // driven by uart_tx_model, connects to DUT's rx_line
    reg parity_en;

    wire [DATA_BITS-1:0] rx_data;
    wire                 rx_valid;
    wire                 frame_error;
    wire                 parity_error;

    integer tests  = 0;
    integer errors = 0;

    // System clock: 50 MHz -> 20ns period
    always #10 clk = ~clk;

    uart_rx #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE(BAUD_RATE),
        .OVERSAMPLE(OVERSAMPLE),
        .DATA_BITS(DATA_BITS),
        .PARITY_TYPE("EVEN")
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .rx_line(tx_line),
        .parity_en(parity_en),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .frame_error(frame_error),
        .parity_error(parity_error)
    );

    // Waveform dump
    initial begin
        $dumpfile("waveforms.vcd");
        $dumpvars(0, uart_rx_tb);
    end

    // Shared tasks - included so they can access this module's signals directly
    `include "uart_tx_model.sv"
    `include "test_cases.sv"

    initial begin
        // Init
        clk       = 0;
        rst_n     = 0;
        tx_line   = 1'b1;   // idle high
        parity_en = 1'b0;

        #100;
        rst_n = 0;
        #40;
        rst_n = 1;
        #100;

        // -----------------------------------------------------------
        // Group 1: Normal reception, no parity
        // -----------------------------------------------------------
        parity_en = 1'b0;
        #(BIT_PERIOD * 2);
        test_normal_no_parity(8'h55, "T1_Pattern_0x55");
        #(BIT_PERIOD * 2);
        test_normal_no_parity(8'hAA, "T2_Pattern_0xAA");
        #(BIT_PERIOD * 2);
        test_normal_no_parity(8'h00, "T3_AllZeros");
        #(BIT_PERIOD * 2);
        test_normal_no_parity(8'hFF, "T4_AllOnes");
        #(BIT_PERIOD * 2);
        test_normal_no_parity(8'h3C, "T5_RandomByte");

        // -----------------------------------------------------------
        // Group 2: Normal reception, with even parity
        // -----------------------------------------------------------
        parity_en = 1'b1;
        #(BIT_PERIOD * 2);
        test_normal_with_parity(8'h55, 1'b1, "T6_EvenParity_0x55");
        #(BIT_PERIOD * 2);
        test_normal_with_parity(8'hAA, 1'b1, "T7_EvenParity_0xAA");
        #(BIT_PERIOD * 2);
        test_normal_with_parity(8'h0F, 1'b1, "T8_EvenParity_0x0F");

        // -----------------------------------------------------------
        // Group 3: Frame error (bad stop bit)
        // -----------------------------------------------------------
        parity_en = 1'b0;
        #(BIT_PERIOD * 2);
        test_frame_error(8'h77, 1'b0, "T9_FrameError_NoParity");

        parity_en = 1'b1;
        #(BIT_PERIOD * 2);
        test_frame_error(8'h77, 1'b1, "T10_FrameError_WithParity");

        // -----------------------------------------------------------
        // Group 4: Parity error (corrupted parity bit)
        // -----------------------------------------------------------
        parity_en = 1'b1;
        #(BIT_PERIOD * 2);
        test_parity_error(8'h55, 1'b1, "T11_ParityError_0x55");
        #(BIT_PERIOD * 2);
        test_parity_error(8'hFF, 1'b1, "T12_ParityError_0xFF");

        // -----------------------------------------------------------
        // Group 5: Back-to-back frames (no gap between transmissions)
        // -----------------------------------------------------------
        parity_en = 1'b0;
        #(BIT_PERIOD * 2);
        test_normal_no_parity(8'h11, "T13_BackToBack_A");
        test_normal_no_parity(8'h22, "T14_BackToBack_B");
        test_normal_no_parity(8'h33, "T15_BackToBack_C");

        // -----------------------------------------------------------
        // Summary
        // -----------------------------------------------------------
        $display("----------------------------------------");
        $display("TESTS RUN: %0d, ERRORS: %0d", tests, errors);
        if (errors == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: SOME TESTS FAILED");
        $display("----------------------------------------");

        #1000;
        $finish;
    end

endmodule