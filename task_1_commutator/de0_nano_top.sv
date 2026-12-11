// Terasic DE0-Nano (Cyclone IV EP4CE22F17C6), not DE0-Nano-SoC.
module de0_nano_top #(
    parameter bit CLOCK_MASTER = 1'b1,
    parameter int CLOCK_DIVIDE = 10,
    parameter int NETWORK_CLK_MHZ = 50 / CLOCK_DIVIDE,
    parameter int DEBOUNCE_CYCLES = NETWORK_CLK_MHZ * 20_000
) (
    input wire CLOCK_50,
    input wire [1:0] KEY,
    input wire [3:0] SW,
    input wire NET_CLK_IN,
    output wire NET_CLK_OUT,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [7:0] LED,
    output wire [7:0] SEG,
    output wire [3:0] DIG
);
    wire reset_n = ~SW[3]; // No dedicated reset button: SW3=1 resets this node.
    wire [3:0] legacy_led;
    network_top #(
        .CLOCK_MASTER(CLOCK_MASTER), .LOCAL_CLK_MHZ(50),
        .CLOCK_DIVIDE(CLOCK_DIVIDE), .NETWORK_CLK_MHZ(NETWORK_CLK_MHZ),
        .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)
    ) u_network (
        .CLK_LOCAL(CLOCK_50), .CLK_EXTERNAL(NET_CLK_IN),
        .CLK_EXPORT(NET_CLK_OUT), .RESET(reset_n), .KEY(KEY),
        // Existing top inverts its switches; native DE0 switches use high=1.
        .SW(~SW[1:0]), .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT),
        .LED(legacy_led), .SEG(SEG), .DIG(DIG)
    );
    // DE0-Nano LEDs are active high. SEG/DIG are for an external active-low
    // multiplexed display; there is NO onboard seven-segment display.
    assign LED = {CLOCK_MASTER, SW[3], 2'b00, ~legacy_led};
endmodule
