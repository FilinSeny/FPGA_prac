// Static source selection: role and divider are fixed at elaboration.
// This clock never stops for a node reset; otherwise synchronous resets on
// the other nodes could never complete. FPGA power-up initializes the divider.
module network_clock #(
    parameter bit CLOCK_MASTER = 1'b1,
    parameter int CLOCK_DIVIDE = 1
) (
    input  wire clk_local,
    input  wire clk_external,
    output wire clk_network,
    output wire clk_export
);
    generate
        if (CLOCK_MASTER) begin : g_master
            clock_divider #(.DIVIDE(CLOCK_DIVIDE)) u_divider (
                .clk_in(clk_local), .clk_out(clk_network)
            );
            assign clk_export = clk_network;
        end else begin : g_slave
            // No local divider on slaves: consume the master's final clock.
            assign clk_network = clk_external;
            assign clk_export = 1'b0; // Dedicated output; leave disconnected.
        end
    endgenerate
    // synthesis translate_off
    initial if (CLOCK_DIVIDE < 1) $fatal(1, "CLOCK_DIVIDE must be >= 1");
    // synthesis translate_on
endmodule
