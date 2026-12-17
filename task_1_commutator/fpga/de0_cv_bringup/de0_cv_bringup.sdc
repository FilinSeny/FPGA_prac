create_clock -name local50 -period 20.000 [get_ports CLOCK_50]
set_false_path -to [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
derive_clock_uncertainty
