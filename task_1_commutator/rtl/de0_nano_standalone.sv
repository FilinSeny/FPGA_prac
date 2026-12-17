// Terasic DE0-Nano EP4CE22F17C6, local 50 MHz, external common-cathode display.
module de0_nano_standalone #(
    parameter int CLK_MHZ = 50,
    parameter int DEBOUNCE_CYCLES = CLK_MHZ * 20_000,
    parameter bit SEG_ACTIVE_LOW = 1'b0,
    parameter bit DIG_ACTIVE_LOW = 1'b0,
    parameter CONFIG_FILE = "../../data/config.mem",
    parameter ROUTE_FILE = ""
) (
    input wire CLOCK_50,
    input wire [1:0] KEY,
    input wire [3:0] SW,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [7:0] LED, SEG,
    output wire [3:0] DIG
);
    wire [7:0] seg_n;
    wire [3:0] dig_n, legacy_led;
    top #(.CLK_MHZ(CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES),
        .CONFIG_FILE(CONFIG_FILE), .ROUTE_FILE(ROUTE_FILE)) u_top (
        .CLK(CLOCK_50), .RESET(~SW[3]), .KEY(KEY), .SW(~SW[1:0]),
        .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT), .LED(legacy_led),
        .SEG(seg_n), .DIG(dig_n));
    external_seven_seg_adapter #(.SEG_ACTIVE_LOW(SEG_ACTIVE_LOW),
        .DIG_ACTIVE_LOW(DIG_ACTIVE_LOW)) u_external_display (
        .clk(CLOCK_50), .rst(SW[3]), .seg_n(seg_n), .dig_n(dig_n),
        .SEG(SEG), .DIG(DIG));
    assign LED = {1'b0, SW[3], 2'b00, ~legacy_led};
endmodule
