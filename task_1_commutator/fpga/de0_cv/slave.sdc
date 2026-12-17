source [file join [file dirname [info script]] clock_settings.tcl]
# CLK remains the local 50 MHz display clock. Core uses NET_CLK_IN.
create_clock -name local50 -period 20.000 [get_ports CLOCK_50]
set high_ns [expr {$STA_NETWORK_DIVIDE == 1 ? 10.0 : 20.0 * ($STA_NETWORK_DIVIDE / 2)}]
create_clock -name network -period $STA_NETWORK_PERIOD_NS -waveform [list 0 $high_ns] [get_ports NET_CLK_IN]
set io_clock network
source [file join [file dirname [info script]] link_io.sdc]
derive_clock_uncertainty
