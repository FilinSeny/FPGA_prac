// Standalone FPGA clock divider. Parameters are fixed at elaboration.
// ENABLE=0 or DIVIDE=1 bypasses the counter. f_out = f_in / DIVIDE.
// Free-running: a router reset must not stop clocks supplied to other nodes.
// Registers use FPGA power-up initialization; no runtime clock switching.
module clock_divider #(
    parameter int DIVIDE = 10,
    parameter bit ENABLE = 1'b1
) (
    input  wire clk_in,
    output wire clk_out
);
    generate
        if (!ENABLE || DIVIDE == 1) begin : g_bypass
            assign clk_out = clk_in;
        end else begin : g_divide
            localparam int WIDTH = (DIVIDE > 1) ? $clog2(DIVIDE) : 1;
            localparam int HIGH_CYCLES = DIVIDE / 2;
            logic [WIDTH-1:0] count = WIDTH'(DIVIDE - 1);
            (* preserve, dont_merge *) logic divided = 1'b0;
            always_ff @(posedge clk_in) begin
                if (count == DIVIDE - 1) begin
                    count <= '0;
                    divided <= 1'b1;
                end else begin
                    count <= count + 1'b1;
                    if (count == HIGH_CYCLES - 1)
                        divided <= 1'b0;
                end
            end
            // Even DIVIDE: 50% duty cycle. Odd DIVIDE: floor(DIVIDE/2)
            // input periods high and ceil(DIVIDE/2) input periods low.
            assign clk_out = divided;
        end
    endgenerate
    // synthesis translate_off
    initial if (ENABLE && DIVIDE < 1)
        $fatal(1, "clock_divider: DIVIDE must be >= 1 when enabled");
    // synthesis translate_on
endmodule
