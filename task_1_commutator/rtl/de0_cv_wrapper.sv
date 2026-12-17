// Terasic DE0-CV 5CEBA4F23C7. Native active-low buttons and HEX displays.
module de0_cv_wrapper #(
    parameter bit CLOCK_MASTER = 1'b1,
    parameter bit ENABLE_CLOCK_DIVIDER = 1'b1,
    parameter bit ENABLE_SHORT_KEY_FILTER = 1'b1,
    parameter int CLOCK_DIVIDE = 10_000_000,
    parameter int SHORT_KEY_CYCLES = 4,
    parameter int EFFECTIVE_DIVIDE = ENABLE_CLOCK_DIVIDER ? CLOCK_DIVIDE : 1,
    parameter int NETWORK_CLK_HZ = 50_000_000 / EFFECTIVE_DIVIDE,
    parameter int NETWORK_CLK_MHZ = NETWORK_CLK_HZ / 1_000_000,
    parameter int DEBOUNCE_CYCLES = ENABLE_SHORT_KEY_FILTER ? SHORT_KEY_CYCLES :
        ((50_000_000 / EFFECTIVE_DIVIDE + 49) / 50),
    parameter CONFIG_FILE = "../../data/config.mem",
    parameter ROUTE_FILE = ""
) (
    input wire CLOCK_50, RESET_N,
    input wire [1:0] KEY, SW,
    input wire NET_CLK_IN,
    output wire NET_CLK_OUT,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);
    wire [7:0] seg_n;
    wire [3:0] dig_n, legacy_led;
    network_top #(.CLOCK_MASTER(CLOCK_MASTER), .CLOCK_DIVIDE(EFFECTIVE_DIVIDE),
        .NETWORK_CLK_MHZ(NETWORK_CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES),
        .CONFIG_FILE(CONFIG_FILE), .ROUTE_FILE(ROUTE_FILE)) u_network (
        .CLK_LOCAL(CLOCK_50), .CLK_EXTERNAL(NET_CLK_IN), .CLK_EXPORT(NET_CLK_OUT),
        .RESET(RESET_N), .KEY(KEY), .SW(~SW), .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT),
        .LED(legacy_led), .SEG(seg_n), .DIG(dig_n));
    de0_cv_hex_adapter u_hex (.clk(CLOCK_50), .rst(!RESET_N),
        .seg_n(seg_n), .dig_n(dig_n),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2), .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5));
    assign LEDR = {CLOCK_MASTER, !RESET_N, 4'b0000, ~legacy_led};
endmodule
