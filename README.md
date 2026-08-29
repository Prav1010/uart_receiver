# UART Receiver (with 16x Oversampling)

A configurable UART receiver implemented in Verilog, supporting 8 data bits (LSB-first), optional parity checking (even/odd), and frame/parity error detection. Uses 16x oversampling with mid-bit sampling for reliable, noise-tolerant reception. Includes a full behavioral UART transmitter model for testbench stimulus and a comprehensive, self-checking test suite.

## Features

- Standard UART frame: 1 start bit, 8 data bits (LSB-first), optional parity bit, 1 stop bit
- Configurable baud rate and system clock frequency (via parameters)
- 16x oversampling with mid-bit sample-point detection
- Runtime-toggleable parity checking (`parity_en` input), even or odd (`PARITY_TYPE` parameter)
- Frame error detection (invalid stop bit)
- Parity error detection (mismatched parity bit)
- Parallel data output with single-cycle `rx_valid` pulse
- Back-to-back frame support (no mandatory idle gap beyond the stop bit)

## Module Hierarchy
uart_rx (top-level FSM)
├── baud_counter (generates 16x oversample tick from system clock)
├── sample_detector (finds mid-bit sample point using the 16x tick)
└── deserializer (shift register: builds parallel byte + captures parity bit)


See `docs/state_machine.md` for the full FSM state diagram, `docs/timing_analysis.md` for cycle-by-cycle timing diagrams, and `docs/uart_spec.md` for the complete protocol breakdown.

## Port Description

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

## Parameters

| Parameter | Default | Description |
|-----------|---------|--------------|
| CLK_FREQ_HZ | 50,000,000 | System clock frequency |
| BAUD_RATE | 115,200 | Target UART baud rate |
| OVERSAMPLE | 16 | Samples per bit period |
| DATA_BITS | 8 | Number of data bits per frame |
| PARITY_TYPE | "EVEN" | Parity convention ("EVEN" or "ODD"), used when parity_en = 1 |

## State Machine (Summary)

IDLE -> START -> DATA (x8 bits) -> [PARITY] -> STOP -> IDLE

Full diagram with all transition conditions: see `docs/state_machine.md`.

## Test Cases

| # | Test | Description | Expected Result |
|---|------|--------------|-------------------|
| T1-T5 | Normal data, no parity | Various byte patterns (0x55, 0xAA, 0x00, 0xFF, 0x3C) | rx_valid=1, rx_data matches sent byte |
| T6-T8 | Normal data, even parity | Bytes with correct even parity bit | rx_valid=1, rx_data matches, no parity_error |
| T9-T10 | Frame error | Bad (low) stop bit, with and without parity enabled | frame_error=1, rx_valid=0 |
| T11-T12 | Parity error | Correct frame but deliberately corrupted parity bit | parity_error=1, rx_valid=0 |
| T13-T15 | Back-to-back frames | Three frames sent with no gap beyond the stop bit | Each frame correctly received in sequence |

Full test implementation: `tb/test_cases.sv`. Test sequencing: `tb/uart_rx_tb.sv`.

## Example Waveform

![UART RX waveform](docs/uart_rx_waveform.png)

*Captured in Vivado's simulator: `tx_line` shows the start bit, 8 data bits, and stop bit sequence; `rx_data` correctly transitions from the previous frame's value (0x00) to the newly received byte (0x55) at the frame boundary.*

## How to Run

```bash
cd sim
./run.sh
```

This compiles the RTL and testbench, elaborates the design, and runs the simulation using Xilinx Vivado's simulator (`xvlog`, `xelab`, `xsim`). Waveforms are saved in `sim/waveforms/`.

## Repository Structure
uart_receiver/
├── rtl/
│ ├── uart_rx.v # Top-level FSM
│ ├── baud_counter.v # 16x oversample tick generator
│ ├── deserializer.v # Shift register + parity capture
│ └── sample_detector.v # Mid-bit sample point detection
├── tb/
│ ├── uart_rx_tb.sv # Main testbench
│ ├── uart_tx_model.sv # Behavioral UART TX model (test stimulus)
│ └── test_cases.sv # Structured test case tasks
├── sim/
│ ├── run.sh
│ └── waveforms/
├── docs/
│ ├── uart_spec.md # Protocol breakdown
│ ├── state_machine.md # FSM diagram + transition logic
│ └── timing_analysis.md # Cycle-by-cycle timing diagrams
├── verify/
│ └── formal_proof/ # (optional, advanced - not yet populated)
└── README.md