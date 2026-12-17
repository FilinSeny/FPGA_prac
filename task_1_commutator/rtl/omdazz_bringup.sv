// Board diagnostic: initialized oscillator counter, static display drive.
// RESET and keys do not gate the counter. SW selects display polarity.
module omdazz_bringup (
    input wire CLK, RESET,
    input wire [1:0] KEY, SW,
    output wire [3:0] LED,
    output wire [7:0] SEG,
    output wire [3:0] DIG
);
    reg [25:0] heartbeat = 26'd0;
    always @(posedge CLK) heartbeat <= heartbeat + 1'b1;
    assign LED[0] = ~heartbeat[25];
    assign LED[1] = KEY[0];
    assign LED[2] = KEY[1];
    assign LED[3] = RESET;
    assign SEG = SW[0] ? 8'h00 : 8'hff;
    assign DIG = SW[1] ? 4'b1110 : 4'b0001;
endmodule
