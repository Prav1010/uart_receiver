# UART Receiver State Machine

## 1. State Diagram (ASCII)
                          falling_edge on rx_line
                +------------------------------------------+
                |                                            v
          +-----------+                                +-----------+
          |           |                                |           |
 +------->|   IDLE    |                                |   START   |
 |        |           |                                |           |
 |        +-----------+                                +-----------+
 |                                                             |
 |                                                sample_pulse |
 |                                          (mid-bit check)    |
 |                                                             v
 |                                              +--------------------------+
 |                                              | rx_sync == 0 ?            |
 |                                              |  YES -> go to DATA        |
 |                                              |  NO  -> false start,      |
 |                                              |         return to IDLE    |
 
*(Note: the false-start-glitch path returns directly to IDLE, not through DATA - the diagram shows this via the "NO -> return to IDLE" branch from the START-state decision box.)*

## 2. State Descriptions

| State | Encoding | Purpose |
|-------|----------|---------|
| `S_IDLE` | 3'd0 | Line is idle (high); waiting for a falling edge to signal a new frame's start bit |
| `S_START` | 3'd1 | Timing the start bit; at the mid-bit sample point, confirms the line is still low (valid start) or high (false glitch) |
| `S_DATA` | 3'd2 | Sampling 8 data bits, one per bit period, at each bit's midpoint; shifting each into the deserializer |
| `S_PARITY` | 3'd3 | Sampling and capturing the parity bit (only entered if `parity_en = 1`) |
| `S_STOP` | 3'd4 | Sampling the stop bit; checks it's high (valid frame) or low (framing error); on a valid stop bit, also checks parity if enabled |

## 3. Transition Triggers

| Signal | Meaning |
|--------|---------|
| `falling_edge` | Combinational: synchronized `rx_line` transitioned from 1 to 0 this cycle - only acted on in `S_IDLE` |
| `sample_pulse` | From `sample_detector`: pulses once per bit period, timed at the bit's midpoint (the 8th of 16 oversample ticks) |
| `bit_count == DATA_BITS-1` | Internal counter reaching 7 (0-indexed) after the 8th data bit's `sample_pulse`, meaning all data bits have been received |

## 4. Why a Glitch on the Start Bit Returns to IDLE (Not DATA)

If the line goes low briefly (noise/glitch) but returns high before the mid-bit sample point in `S_START`, this was never a real start bit — a genuine start bit stays low for the *entire* bit period. The FSM correctly identifies this as a false trigger and returns to `S_IDLE` to wait for the next real falling edge, rather than proceeding to sample data bits that don't correspond to an actual frame.

## 5. One-Cycle Pulse Convention

`rx_valid`, `frame_error`, and `parity_error` are all designed as single-clock-cycle pulses (not held/latched), following the convention that a downstream consumer of this receiver should capture the data/error on the same cycle the pulse is high. This keeps the receiver's output timing simple and avoids the FSM needing to track "has this already been reported" state across cycles.