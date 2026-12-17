source [file join [file dirname [info script]] clock_settings.tcl]
# Slave ignores CLOCK_50. Its only functional clock is supplied by the master.
set high_ns [expr {$NETWORK_DIVIDE == 1 ? 10.0 : 20.0 * ($NETWORK_DIVIDE / 2)}]
create_clock -name network -period $NETWORK_PERIOD_NS -waveform [list 0 $high_ns] [get_ports NET_CLK_IN]
set io_clock network
source [file join [file dirname [info script]] link_io.sdc]
derive_clock_uncertainty
