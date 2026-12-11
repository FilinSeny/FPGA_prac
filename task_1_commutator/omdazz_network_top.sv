module omdazz_network_top #(
    parameter bit CLOCK_MASTER = 1'b1,
    parameter int CLOCK_DIVIDE = 10,
    parameter int NETWORK_CLK_MHZ = 50 / CLOCK_DIVIDE,
    parameter int DEBOUNCE_CYCLES = NETWORK_CLK_MHZ * 20_000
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
    network_top #(.CLOCK_MASTER(CLOCK_MASTER), .CLOCK_DIVIDE(CLOCK_DIVIDE),
        .NETWORK_CLK_MHZ(NETWORK_CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES))
    u_network (.CLK_LOCAL(CLK), .CLK_EXTERNAL(NET_CLK_IN), .CLK_EXPORT(NET_CLK_OUT),
        .RESET(RESET), .KEY(KEY), .SW(SW), .DATA_IN(DATA_IN), .DATA_OUT(DATA_OUT),
        .LED(LED), .DIG(DIG), .SEG(SEG));
endmodule
