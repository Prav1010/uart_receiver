# UART Protocol Specification

## 1. Overview

UART (Universal Asynchronous Receiver/Transmitter) is a point-to-point serial protocol with no shared clock line — both sides must independently agree on the bit rate (baud rate) ahead of time. This document describes the frame format this receiver implements and the conventions it assumes.

## 2. Frame Format

A UART frame, in transmission order, consists of:
IDLE --> [START] --> [D0][D1][D2][D3][D4][D5][D6][D7] --> [PARITY]* --> [STOP] --> IDLE

PARITY bit is optional, present only when parity_en = 1

| Field | Bits | Value | Description |
|-------|------|-------|--------------|
| Idle | - | 1 (high) | Line idles high between frames |
| Start bit | 1 | 0 (low) | Falling edge marks the beginning of a frame |
| Data bits | 8 | D0-D7 | Transmitted LSB first (D0 is the least significant bit) |
| Parity bit | 0 or 1 | even/odd | Optional; error-checking bit over the 8 data bits |
| Stop bit | 1 | 1 (high) | Marks the end of the frame; line returns to idle |

This receiver uses **8 data bits, LSB-first, 1 stop bit**, with optional parity — commonly written in shorthand as **8N1** (no parity) or **8E1**/**8O1** (even/odd parity), the most common UART configuration in practice.

## 3. Idle State

Between frames, the line sits **high**. The receiver in this design uses the **falling edge** of the line (high-to-low transition) while in the IDLE state as the signal that a new frame has begun.

## 4. Start Bit

The start bit is always **low** and lasts exactly one bit period. Because the receiver doesn't share a clock with the transmitter, it can't know in advance *exactly* when the start bit begins relative to its own clock — it only detects the falling edge, then times forward from that point using its own local oversample clock. This is why 16x oversampling is used (see Section 6).

## 5. Data Bits

8 data bits follow the start bit, transmitted **least-significant-bit (LSB) first**. This is the standard UART convention (some other serial protocols send MSB first, but UART does not).

## 6. Why 16x Oversampling

Since the receiver's clock and the transmitter's clock are not synchronized, sampling *exactly* once per bit period (as a naive design might) is risky — any small clock frequency mismatch between transmitter and receiver accumulates error over the length of a frame, and sampling too close to a bit transition risks catching a false value mid-transition.

By sampling **16 times** per bit period, the receiver can:
- Detect the start bit's falling edge with fine granularity (within 1/16th of a bit period)
- Sample the actual bit value at the **midpoint** of each bit period (sample #7 or #8 of the 16), which is the point farthest from both the preceding and following bit transitions — the safest, most noise-tolerant place to read the line

This receiver's `baud_counter` generates a tick at 16× the configured baud rate; `sample_detector` counts these ticks within each bit period and pulses `sample_pulse` at the midpoint.

## 7. Parity Bit (Optional)

When `parity_en = 1`, one additional bit follows the 8 data bits, before the stop bit. This design supports both:
- **Even parity**: the parity bit is chosen so that the total number of 1-bits (across the 8 data bits + parity bit) is even.
- **Odd parity**: the parity bit is chosen so that the total number of 1-bits is odd.

The receiver recomputes the expected parity from the received data bits and compares it against the received parity bit. A mismatch asserts `parity_error`.

## 8. Stop Bit

The stop bit is always **high** and lasts one bit period, returning the line to its idle state. The receiver checks that the line is actually high at the expected stop-bit sample point — if it isn't, this indicates the frame was misaligned or corrupted, and `frame_error` is asserted.

## 9. Error Conditions

| Error | Condition | Behavior |
|-------|-----------|----------|
| Frame error | Stop bit sampled as 0 instead of 1 | `frame_error` pulses high for 1 cycle; `rx_valid` stays low; `rx_data` not updated |
| Parity error | Received parity bit doesn't match recomputed expected parity | `parity_error` pulses high for 1 cycle; `rx_valid` stays low; `rx_data` not updated |

Both error flags and `rx_valid` are mutually exclusive, 1-clock-cycle pulses — exactly one (or none, if still mid-frame) is high on any given clock cycle.

## 10. Port Summary

| Port | Direction | Width | Description |
|------|-----------|-------|--------------|
| clk | input | 1 | System clock |
| rst_n | input | 1 | Active-low async reset |
| rx_line | input | 1 | Asynchronous serial input |
| parity_en | input | 1 | 1 = expect a parity bit in each frame |
| rx_data | output | 8 | Received parallel byte (valid when rx_valid pulses) |
| rx_valid | output | 1 | 1-cycle pulse: frame received successfully |
| frame_error | output | 1 | 1-cycle pulse: framing error (bad stop bit) |
| parity_error | output | 1 | 1-cycle pulse: parity mismatch |

## 11. Parameters

| Parameter | Values | Description |
|-----------|--------|--------------|
| CLK_FREQ_HZ | e.g. 50,000,000 | System clock frequency, used to derive the baud tick divider |
| BAUD_RATE | e.g. 115,200 | Target serial baud rate |
| OVERSAMPLE | 16 (fixed for this design) | Samples per bit period |
| DATA_BITS | 8 | Number of data bits per frame |
| PARITY_TYPE | "EVEN" or "ODD" | Parity convention used when parity_en = 1 |