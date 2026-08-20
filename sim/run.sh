#!/bin/bash
# Simulation run script for UART receiver
# Uses Xilinx Vivado simulator (xvlog, xelab, xsim)

set -e

mkdir -p waveforms
cd waveforms

echo "=== Compiling RTL ==="
xvlog --sv ../../rtl/baud_counter.v
xvlog --sv ../../rtl/sample_detector.v
xvlog --sv ../../rtl/deserializer.v
xvlog --sv ../../rtl/uart_rx.v

echo "=== Compiling Testbench ==="
xvlog --sv -i ../../tb ../../tb/uart_rx_tb.sv

echo "=== Elaborating design ==="
xelab uart_rx_tb -s uart_rx_tb_sim

echo "=== Running simulation ==="
xsim uart_rx_tb_sim -runall

echo "=== Simulation complete ==="
echo "Waveform saved as waveforms.vcd in sim/waveforms/"

cd ..