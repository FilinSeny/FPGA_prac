# Shared by QSF and SDC. Use the same values on every node in one network.
set NETWORK_DIVIDE 10
if {$NETWORK_DIVIDE ni {1 2 5 10 25 50}} {
    error "Existing core requires integer MHz: divide 50 by 1,2,5,10,25,50"
}
set NETWORK_MHZ [expr {50 / $NETWORK_DIVIDE}]
set NETWORK_PERIOD_NS [expr {1000.0 / $NETWORK_MHZ}]
# Initial lab budgets, NOT measured cable/FPGA timing. Update after STA/measurement.
set LINK_INPUT_MAX_NS 15.0
set LINK_INPUT_MIN_NS 1.0
set LINK_OUTPUT_SETUP_NS 15.0
set LINK_OUTPUT_HOLD_NS 1.0
