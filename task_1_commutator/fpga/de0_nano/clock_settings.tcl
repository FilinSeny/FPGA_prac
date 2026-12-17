# Sourced by SDC. Use the same hardware settings on every network node.
# Top-level parameters shared with timing constraints.
# Read literal defaults from the top: change only de0_nano_wrapper.sv.
# Fail explicitly if defaults are rewritten as expressions rather than literals.
set h [open [file join [file dirname [info script]] ../../rtl/de0_nano_wrapper.sv] r]
set top_source [read $h]
close $h
proc read_top_bit {top_source name} {
    if {![regexp [format {parameter\s+bit\s+%s\s*=\s*1'b([01])} $name] $top_source _ v]} {
        error "Expected literal bit parameter $name in de0_nano_wrapper.sv"
    }
    return $v
}
proc read_top_int {top_source name} {
    if {![regexp [format {parameter\s+int\s+%s\s*=\s*([0-9][0-9_]*)} $name] $top_source _ v]} {
        error "Expected literal integer parameter $name in de0_nano_wrapper.sv"
    }
    return [string map {_ {}} $v]
}
set ENABLE_SLOW_CLOCK [read_top_bit $top_source ENABLE_CLOCK_DIVIDER]
set ENABLE_SHORT_KEYS [read_top_bit $top_source ENABLE_SHORT_KEY_FILTER]
set SLOW_CLOCK_DIVIDE [read_top_int $top_source CLOCK_DIVIDE]
set KEY_FILTER_CYCLES [read_top_int $top_source SHORT_KEY_CYCLES]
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

# Quartus 21.1 TimeQuest rejects periods above 2147483.647 ns.
# For slower hardware, analyze against a stricter 1 ms period. This changes
# only STA, never the RTL divider or the real network clock (default 5 Hz).
# This model is for synchronous setup/hold checks, not real pulse-width or
# network latency certification. Check actual waveforms separately.
set STA_NETWORK_DIVIDE [expr {min($NETWORK_DIVIDE, 50000)}]
set STA_NETWORK_PERIOD_NS [expr {20.0 * $STA_NETWORK_DIVIDE}]
if {$STA_NETWORK_DIVIDE != $NETWORK_DIVIDE} {
    puts "INFO: Hardware network clock: $NETWORK_HZ Hz; conservative STA model: 1000 Hz"
}
