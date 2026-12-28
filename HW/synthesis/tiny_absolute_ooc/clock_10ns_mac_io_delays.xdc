# MAC timing characterization assumptions:
# - All non-clock inputs arrive no later than 2 ns after the active edge.
# - All outputs have a 1 ns maximum external delay budget.
# Min delays are zero. These are explicit interface assumptions, not measured
# board I/O delays. The clock-only baseline remains clock_10ns.xdc.
create_clock -name clk -period 10.000 [get_ports clk]
set mac_inputs [get_ports {reset in_valid bias[*] feature_matrix[*] weight_matrix[*]}]
set mac_outputs [get_ports {output_matrix[*] out_valid}]
set_input_delay -clock clk -min 0.000 $mac_inputs
set_input_delay -clock clk -max 2.000 $mac_inputs
set_output_delay -clock clk -min 0.000 $mac_outputs
set_output_delay -clock clk -max 1.000 $mac_outputs
