// Terasic DE0-Nano EP4CE22F17C6, not DE0-Nano-SoC.
module de0_nano_wrapper #(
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
    parameter bit SEG_ACTIVE_LOW = 1'b0,
    parameter bit DIG_ACTIVE_LOW = 1'b0,
    parameter CONFIG_FILE = "../../data/config.mem",
    parameter ROUTE_FILE = ""
) (
    input wire CLOCK_50,
    input wire [1:0] KEY,
    input wire [3:0] SW,
    input wire NET_CLK_IN,
    output wire NET_CLK_OUT,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [7:0] LED, SEG,
    output wire [3:0] DIG
);
    wire [7:0] seg_n;
    wire [3:0] dig_n;
    wire reset_n = ~SW[3];
    wire [3:0] legacy_led;
    network_top #(.CLOCK_MASTER(CLOCK_MASTER), .CLOCK_DIVIDE(EFFECTIVE_DIVIDE),
        .NETWORK_CLK_MHZ(NETWORK_CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES),
        .CONFIG_FILE(CONFIG_FILE), .ROUTE_FILE(ROUTE_FILE)) u_network (
        .CLK_LOCAL(CLOCK_50), .CLK_EXTERNAL(NET_CLK_IN), .CLK_EXPORT(NET_CLK_OUT),
        .RESET(reset_n), .KEY(KEY), .SW(~SW[1:0]),
        .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT), .LED(legacy_led), .SEG(seg_n), .DIG(dig_n));
    external_seven_seg_adapter #(.SEG_ACTIVE_LOW(SEG_ACTIVE_LOW),
        .DIG_ACTIVE_LOW(DIG_ACTIVE_LOW)) u_external_display (
        .clk(CLOCK_50), .rst(SW[3]), .seg_n(seg_n), .dig_n(dig_n),
        .SEG(SEG), .DIG(DIG));
    assign LED = {CLOCK_MASTER, SW[3], 2'b00, ~legacy_led};
endmodule
