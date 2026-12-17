# Remote wrapper launches bits on falling edges; receiver captures rising edges.
# Include remote tCO, cable delay and relative clock skew in these budgets.
set_input_delay -clock $io_clock -clock_fall -max $LINK_INPUT_MAX_NS [get_ports {DATA_IN[*]}]
set_input_delay -clock $io_clock -clock_fall -min $LINK_INPUT_MIN_NS [get_ports {DATA_IN[*]}]
set_output_delay -clock $io_clock -max $LINK_OUTPUT_SETUP_NS [get_ports {DATA_OUT[*]}]
set_output_delay -clock $io_clock -min [expr {-$LINK_OUTPUT_HOLD_NS}] [get_ports {DATA_OUT[*]}]
# Only human controls/reset/display are asynchronous. DATA paths stay timed.
set_false_path -from [get_ports {KEY[*]}] -to [get_registers {*|key_meta[*]}]
set_false_path -from [get_ports {SW[*]}] -to [get_registers {*|address_meta[*]}]
set_false_path -from [get_ports {RESET_N}]
set_false_path -to [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]

# Explicit bundled-data CDC for slow display snapshots, no combinational bus sampling.
set_false_path -from [get_registers {*|display_toggle}] -to [get_registers {*|display_meta}]
set_false_path -from [get_registers {*|display_snapshot[*]}] -to [get_registers {*|display_local[*]}]

set_false_path -from [get_registers {*|display_seen}] -to [get_registers {*|display_ack_meta}]
