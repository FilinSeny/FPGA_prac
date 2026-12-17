// Hardware-only wrapper. Existing top and all core testbenches are unchanged.
module network_top #(
    parameter bit CLOCK_MASTER = 1'b1,
    parameter int LOCAL_CLK_MHZ = 50,
    parameter int CLOCK_DIVIDE = 10,
    // On a slave this is the received frequency, NOT its local oscillator.
    parameter int NETWORK_CLK_MHZ = LOCAL_CLK_MHZ / CLOCK_DIVIDE,
    parameter int DEBOUNCE_CYCLES = 4,
    parameter bit REGISTER_LINK_OUTPUTS = 1'b1,
    parameter CONFIG_FILE = "../data/config.mem",
    parameter ROUTE_FILE = ""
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

    wire [15:0] core_display;
    network_node #(.CLK_MHZ(LOCAL_CLK_MHZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .CONFIG_FILE(CONFIG_FILE), .ROUTE_FILE(ROUTE_FILE))
        u_top (.CLK(clk_network), .RESET(RESET), .KEY(KEY), .SW(SW),
               .DATA_IN(DATA_IN), .DATA_OUT(data_raw), .LED(LED),
               .SEG(), .DIG(), .display_value(core_display));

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
    // Bundled-data CDC: hold snapshot until the fast display acknowledges it.
    // Request and acknowledgement both cross two synchronizer stages.
    logic [15:0] display_snapshot = '0;
    logic display_toggle = 0;
    (* async_reg = "true" *) logic display_ack_meta=0, display_ack_sync=0;
    logic display_seen=0;
    always_ff @(negedge clk_network or negedge RESET) begin
        if (!RESET) begin
            display_snapshot <= '0;
            display_toggle <= 0;
            display_ack_meta <= 0; display_ack_sync <= 0;
        end else begin
            display_ack_meta <= display_seen;
            display_ack_sync <= display_ack_meta;
            if(display_ack_sync == display_toggle) begin
                display_snapshot <= core_display;
                display_toggle <= ~display_toggle;
            end
        end
    end
    (* async_reg = "true" *) logic display_meta=0, display_sync=0;
    logic [15:0] display_local='0;
    always_ff @(posedge CLK_LOCAL or negedge RESET) begin
        if (!RESET) begin
            display_meta <= 0; display_sync <= 0; display_seen <= 0;
            display_local <= '0;
        end else begin
            display_meta <= display_toggle;
            display_sync <= display_meta;
            display_seen <= display_sync;
            if(display_sync != display_seen) display_local <= display_snapshot;
        end
    end
    seven_seg_disp #(.w_digit(4),.clk_mhz(LOCAL_CLK_MHZ)) display (
        .clk(CLK_LOCAL),.rst(!RESET),.number(display_local),.dots(4'b0),
        .abcdefgh(SEG),.digit(DIG));
    // synthesis translate_off
    initial begin
        if (CLOCK_DIVIDE < 1 || DEBOUNCE_CYCLES < 1)
            $fatal(1,"Invalid network parameters");
    end
    // synthesis translate_on
endmodule
