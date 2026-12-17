source [file join [file dirname [info script]] clock_settings.tcl]
create_clock -name local50 -period 20.000 [get_ports CLOCK_50]
if {$STA_NETWORK_DIVIDE == 1} {
    set io_clock local50
} else {
    # Counter edges are all derived from rising edges of local50.
    set edge_list [list 1 [expr {1 + 2 * ($STA_NETWORK_DIVIDE / 2)}] [expr {1 + 2 * $STA_NETWORK_DIVIDE}]]
    set divider_reg [get_registers {*|u_clock|*u_divider|*divided}]
    if {[get_collection_size $divider_reg] != 1} {
        error "Expected one preserved network divider register"
    }
    create_generated_clock -name network -source [get_ports CLOCK_50] -edges $edge_list $divider_reg
    set io_clock network
}
create_generated_clock -name forwarded -source [get_ports CLOCK_50] -edges [expr {$STA_NETWORK_DIVIDE == 1 ? {1 2 3} : $edge_list}] [get_ports NET_CLK_OUT]
source [file join [file dirname [info script]] link_io.sdc]
derive_clock_uncertainty
