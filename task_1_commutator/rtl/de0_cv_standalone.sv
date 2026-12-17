module de0_cv_standalone #(
    parameter int CLK_MHZ = 50,
    parameter int DEBOUNCE_CYCLES = CLK_MHZ * 20_000,
    parameter CONFIG_FILE = "../../data/config.mem",
    parameter ROUTE_FILE = ""
) (
    input wire CLOCK_50, RESET_N,
    input wire [1:0] KEY, SW,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);
    wire [7:0] seg_n;
    wire [3:0] dig_n, legacy_led;
    top #(.CLK_MHZ(CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES),
        .CONFIG_FILE(CONFIG_FILE), .ROUTE_FILE(ROUTE_FILE)) u_top (
        .CLK(CLOCK_50), .RESET(RESET_N), .KEY(KEY), .SW(~SW),
        .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT), .LED(legacy_led), .SEG(seg_n), .DIG(dig_n));
    de0_cv_hex_adapter u_hex (.clk(CLOCK_50), .rst(!RESET_N),
        .seg_n(seg_n), .dig_n(dig_n),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2), .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5));
    assign LEDR = {1'b0, !RESET_N, 4'b0000, ~legacy_led};
endmodule
