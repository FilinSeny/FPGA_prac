create_clock -name local50 -period 20.000 [get_ports CLOCK_50]
set_false_path -to [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
set_false_path -from [get_ports RESET_N]
set_false_path -from [get_ports {KEY[*]}] -to [get_registers {*|key_meta[*]}]
set_false_path -from [get_ports {SW[*]}] -to [get_registers {*|address_meta[*]}]
# Initial lab budgets; use network projects for actual inter-board links.
set_input_delay -clock local50 -max 15.0 [get_ports {DATA_IN[*]}]
set_input_delay -clock local50 -min 1.0 [get_ports {DATA_IN[*]}]
set_output_delay -clock local50 -max 15.0 [get_ports {DATA_OUT[*]}]
set_output_delay -clock local50 -min -1.0 [get_ports {DATA_OUT[*]}]
derive_clock_uncertainty
