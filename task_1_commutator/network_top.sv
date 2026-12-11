// Hardware-only wrapper. Existing top and all core testbenches are unchanged.
module network_top #(
    parameter bit CLOCK_MASTER = 1'b1,
    parameter int LOCAL_CLK_MHZ = 50,
    parameter int CLOCK_DIVIDE = 10,
    // On a slave this is the received frequency, NOT its local oscillator.
    parameter int NETWORK_CLK_MHZ = LOCAL_CLK_MHZ / CLOCK_DIVIDE,
    parameter int DEBOUNCE_CYCLES = NETWORK_CLK_MHZ * 20_000,
    parameter bit REGISTER_LINK_OUTPUTS = 1'b1
) (
    input wire CLK_LOCAL,
    input wire CLK_EXTERNAL,
    output wire CLK_EXPORT,
    input wire RESET,
    input wire [1:0] KEY,
    input wire [1:0] SW,
    input wire [2:0] DATA_IN,
    output wire [2:0] DATA_OUT,
    output wire [3:0] LED,
    output wire [7:0] SEG,
    output wire [3:0] DIG
);
    wire clk_network;
    wire [2:0] data_raw;
    network_clock #(.CLOCK_MASTER(CLOCK_MASTER), .CLOCK_DIVIDE(CLOCK_DIVIDE))
        u_clock (.clk_local(CLK_LOCAL), .clk_external(CLK_EXTERNAL),
                 .clk_network(clk_network), .clk_export(CLK_EXPORT));

    top #(.CLK_MHZ(NETWORK_CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES))
        u_top (.CLK(clk_network), .RESET(RESET), .KEY(KEY), .SW(SW),
               .DATA_IN(DATA_IN), .DATA_OUT(data_raw), .LED(LED),
               .SEG(SEG), .DIG(DIG));

    generate
        if (REGISTER_LINK_OUTPUTS) begin : g_link
            // Core TX updates on rising edges; physical wires update on falling
            // edges. Every receiver samples on rising edges, giving half a cycle
            // for FPGA output delay, cable delay, input delay and clock skew.
            logic [2:0] tx_pins = '0;
            always_ff @(negedge clk_network or negedge RESET) begin
                if (!RESET) tx_pins <= '0;
                else        tx_pins <= data_raw;
            end
            assign DATA_OUT = tx_pins;
        end else begin : g_direct
            assign DATA_OUT = data_raw;
        end
    endgenerate
    // Existing display API uses integer MHz.
    // Restrict hardware wrapper to >= 1 MHz; slow blink clocks are unsuitable.
    // synthesis translate_off
    initial begin
        if (CLOCK_DIVIDE < 1 || NETWORK_CLK_MHZ < 1 || DEBOUNCE_CYCLES < 1)
            $fatal(1, "Invalid network timing parameters");
        if (CLOCK_MASTER && (LOCAL_CLK_MHZ % CLOCK_DIVIDE != 0 ||
            LOCAL_CLK_MHZ / CLOCK_DIVIDE != NETWORK_CLK_MHZ))
            $fatal(1, "Master frequency must be an integer MHz matching NETWORK_CLK_MHZ");
    end
    // synthesis translate_on
endmodule
