create_clock -name local50 -period 20.000 [get_ports CLK]
set_false_path -from [get_ports {RESET KEY[*] SW[*]}]
set_false_path -to [get_ports {LED[*] SEG[*] DIG[*]}]
derive_clock_uncertainty
