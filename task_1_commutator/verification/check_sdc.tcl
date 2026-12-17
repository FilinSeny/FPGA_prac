# Tcl syntax/context smoke test with mocked TimeQuest APIs, not real STA.
# Usage: tclsh verification/check_sdc.tcl .
proc get_ports {args} { return [lindex $args 0] }
proc get_registers {args} { return [lindex $args 0] }
proc get_collection_size {args} { return 1 }
proc set_input_delay {args} {}
proc set_output_delay {args} {}
proc set_false_path {args} {}
proc derive_clock_uncertainty {args} {}
proc create_clock {args} {
    set p [lindex $args [expr {[lsearch -exact $args -period]+1}]]
    if {$p <= 0 || $p > 2147483.647} { error "Invalid period: $args" }
}
proc create_generated_clock {args} {
    set edges [lindex $args [expr {[lsearch -exact $args -edges]+1}]]
    set period [expr {([lindex $edges 2]-[lindex $edges 0])*10.0}]
    if {$period <= 0 || $period > 2147483.647} { error "Invalid generated clock: $args" }
}
proc load_sdc {path} {
    source $path
    if {$NETWORK_HZ != 5 || $STA_NETWORK_PERIOD_NS != 1000000.0} { error "Incorrect defaults" }
}
foreach board {omdazz de0_nano de0_cv} {
    foreach role {master slave} {
        set path [file join [lindex $argv 0] fpga $board $role.sdc]
        load_sdc $path
        source $path
        puts "PASS $board/$role: procedure and global contexts"
    }
}
