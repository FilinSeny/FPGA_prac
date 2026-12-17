// No RAM/network. Heartbeat is independent of switches and reset.
module de0_nano_bringup #(
    parameter int STEP_CYCLES = 25_000_000,
    parameter bit SEG_ACTIVE_LOW = 1'b0,
    parameter bit DIG_ACTIVE_LOW = 1'b0
) (
    input wire CLOCK_50,
    input wire [1:0] KEY,
    input wire [3:0] SW,
    output wire [7:0] LED, SEG,
    output wire [3:0] DIG
);
    reg [1:0] reset_pipe = 2'b11;
    always @(posedge CLOCK_50 or posedge SW[3]) begin
        if (SW[3]) reset_pipe <= 2'b11;
        else reset_pipe <= {reset_pipe[0], 1'b0};
    end
    wire display_rst = reset_pipe[1];
    reg [25:0] heartbeat = 0;
    localparam int CW = STEP_CYCLES > 1 ? $clog2(STEP_CYCLES) : 1;
    reg [CW-1:0] count = 0;
    reg [4:0] test_index = 0;
    always @(posedge CLOCK_50) begin
        heartbeat <= heartbeat + 1'b1;
        if (count == STEP_CYCLES-1) begin
            count <= 0;
            if (!SW[2]) test_index <= test_index + 1'b1;
        end else count <= count + 1'b1;
    end
    wire [7:0] scan_seg_n;
    wire [3:0] scan_dig_n;
    wire [7:0] test_seg_n = ~(8'b1 << test_index[2:0]);
    wire [3:0] test_dig_n = ~(4'b1 << test_index[4:3]);
    seven_seg_disp #(.clk_mhz(50)) u_scan (
        .clk(CLOCK_50), .rst(display_rst), .number(SW[0] ? 16'h1234 : 16'h8888),
        .dots(4'b0), .abcdefgh(scan_seg_n), .digit(scan_dig_n));
    external_seven_seg_adapter #(.SEG_ACTIVE_LOW(SEG_ACTIVE_LOW),
        .DIG_ACTIVE_LOW(DIG_ACTIVE_LOW)) u_external_display (
        .clk(CLOCK_50), .rst(display_rst),
        .seg_n(SW[1] ? test_seg_n : scan_seg_n),
        .dig_n(SW[1] ? test_dig_n : scan_dig_n), .SEG(SEG), .DIG(DIG));
    assign LED = {SW, ~KEY, 1'b0, heartbeat[25]};
endmodule
