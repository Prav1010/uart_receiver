# UART Receiver Timing Analysis

## 1. Overview

This document shows, cycle by cycle, how the 16x-oversampling sample-point timing works, and how a full frame's timing looks from the falling edge of the start bit through the stop bit.

## 2. Oversample Tick Timing Within One Bit Period

Each bit period is divided into `OVERSAMPLE` (16) equal timing slots by `baud_counter`. `sample_detector` counts these ticks (0 through 15) and asserts `sample_pulse` on tick index 7 - the midpoint of the bit period.

Bit period (1 bit time)
tick: 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15
^
sample_pulse
(midpoint - safest
point to read the
line, farthest from
both edges)


Sampling at tick 7 (rather than tick 0 or tick 15) gives maximum timing margin against:
- Clock frequency mismatch between transmitter and receiver (accumulated drift)
- Line noise or slow signal transitions near a bit edge

## 3. Full Frame Timing Example (8N1, no parity, data = 0x55)

`0x55 = 0b01010101`. Transmitted LSB first: `1, 0, 1, 0, 1, 0, 1, 0`


At the `PARITY` state's `sample_pulse`, the received bit (`0`) is captured and compared against the recomputed expected parity from the 8 data bits. Since they match, no `parity_error` is raised.

## 5. Frame Error Timing (bad stop bit)

If the line is low at the point where the stop bit should be sampled (instead of high), this indicates the frame was misaligned or corrupted:

rx_line: ----+ +---...---+ +--- (stays LOW instead of going HIGH)
| | | |
+---+ +---+
idle|ST | DATA |???| <- expected STOP (high), got LOW

FSM state: IDLE|START| DATA |STOP|IDLE
^
frame_error = 1
rx_valid = 0 (data discarded)


## 6. Back-to-Back Frame Timing

Since the receiver returns to `S_IDLE` immediately after the stop bit and re-arms the falling-edge detector, a new frame's start bit can begin immediately after the previous frame's stop bit completes, with no mandatory idle gap required beyond the stop bit itself:

Frame 1 Frame 2
|<-------------------->| |<-------------------->|
...DATA...|STOP|(idle=1 for |START|DATA...
one bit min)
^
rx_valid pulses here,
IDLE state re-armed
immediately after


This is exercised in the testbench's "back-to-back frames" test group (`T13`-`T15` in `uart_rx_tb.sv`), sending three frames in a row with only the natural 1-bit-period stop/idle gap between them.