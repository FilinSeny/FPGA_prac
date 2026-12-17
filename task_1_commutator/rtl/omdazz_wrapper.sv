module omdazz_wrapper #(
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
    input wire CLK, RESET,
    input wire NET_CLK_IN,
    output wire NET_CLK_OUT,
    input wire [1:0] KEY, SW,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [3:0] LED, DIG,
    output wire [7:0] SEG
);
    network_top #(.CLOCK_MASTER(CLOCK_MASTER), .CLOCK_DIVIDE(EFFECTIVE_DIVIDE),
        .NETWORK_CLK_MHZ(NETWORK_CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .CONFIG_FILE(CONFIG_FILE), .ROUTE_FILE(ROUTE_FILE))
    u_network (.CLK_LOCAL(CLK), .CLK_EXTERNAL(NET_CLK_IN), .CLK_EXPORT(NET_CLK_OUT),
        .RESET(RESET), .KEY(KEY), .SW(SW), .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT),
        .LED(LED), .DIG(DIG), .SEG(SEG));
endmodule
