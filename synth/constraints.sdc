# ====================================================================
# Secure UART synthesis constraints
# Same values as the constraints used for the FINAL_6 run
# (taken from secure_uart_top_mapped.sdc), written compactly.
# Times in ns, capacitance in pF (library units of the "typical" lib).
# ====================================================================

# 100 MHz core clock
create_clock -name core_clk -period 10.0 -waveform {0.0 5.0} [get_ports clk]
set_clock_uncertainty -setup 0.2 [get_clocks core_clk]
set_clock_uncertainty -hold  0.2 [get_clocks core_clk]

# All inputs except the clock
set in_ports [remove_from_collection [all_inputs] [get_ports clk]]
set_input_delay     -clock core_clk 1.0 $in_ports
set_input_transition 0.1 [all_inputs]

# All outputs
set_output_delay -clock core_clk 1.0 [all_outputs]
set_load 0.05 [all_outputs]

# uart_rx_line is asynchronous to clk; it enters through a 2-flop
# synchronizer, so its timing path to the first flop is not meaningful.
set_false_path -from [get_ports uart_rx_line]
