create_clock -name local50 -period 20.000 [get_ports CLOCK_50]
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to [get_ports {LED[*] SEG[*] DIG[*]}]
# Standalone assumes synchronous packet I/O from the same clock, with lab budgets.
# Use network master/slave projects when connecting boards with a shared clock.
set_input_delay -clock local50 -max 15.0 [get_ports {DATA_IN[*]}]
set_input_delay -clock local50 -min 1.0 [get_ports {DATA_IN[*]}]
set_output_delay -clock local50 -max 15.0 [get_ports {DATA_OUT[*]}]
set_output_delay -clock local50 -min -1.0 [get_ports {DATA_OUT[*]}]
derive_clock_uncertainty
