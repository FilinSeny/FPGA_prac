# Shared by QSF and SDC. Use the same values on every node in one network.
# Top-level parameters shared with timing constraints.
# Read literal defaults from the top: change only omdazz_network_top.sv.
# Fail explicitly if defaults are rewritten as expressions rather than literals.
set h [open [file join [file dirname [info script]] ../omdazz_network_top.sv] r]
set top_source [read $h]
close $h
proc read_top_bit {name} {
    global top_source
    if {![regexp [format {parameter\s+bit\s+%s\s*=\s*1'b([01])} $name] $top_source _ v]} {
        error "Expected literal bit parameter $name in omdazz_network_top.sv"
    }
    return $v
}
proc read_top_int {name} {
    global top_source
    if {![regexp [format {parameter\s+int\s+%s\s*=\s*([0-9][0-9_]*)} $name] $top_source _ v]} {
        error "Expected literal integer parameter $name in omdazz_network_top.sv"
    }
    return [string map {_ {}} $v]
}
set ENABLE_SLOW_CLOCK [read_top_bit ENABLE_CLOCK_DIVIDER]
set ENABLE_SHORT_KEYS [read_top_bit ENABLE_SHORT_KEY_FILTER]
set SLOW_CLOCK_DIVIDE [read_top_int CLOCK_DIVIDE]
set KEY_FILTER_CYCLES [read_top_int SHORT_KEY_CYCLES]
set NETWORK_DIVIDE [expr {$ENABLE_SLOW_CLOCK ? $SLOW_CLOCK_DIVIDE : 1}]
if {$NETWORK_DIVIDE < 1 || $NETWORK_DIVIDE > 50000000 || 50000000 % $NETWORK_DIVIDE != 0} {
    error "NETWORK_DIVIDE must divide 50000000 exactly"
}
set NETWORK_HZ [expr {50000000 / $NETWORK_DIVIDE}]
set NETWORK_MHZ [expr {$NETWORK_HZ / 1000000}]
set NETWORK_PERIOD_NS [expr {1000000000.0 / $NETWORK_HZ}]
# Initial lab budgets, NOT measured cable/FPGA timing. Update after STA/measurement.
set LINK_INPUT_MAX_NS 15.0
set LINK_INPUT_MIN_NS 1.0
set LINK_OUTPUT_SETUP_NS 15.0
set LINK_OUTPUT_HOLD_NS 1.0
