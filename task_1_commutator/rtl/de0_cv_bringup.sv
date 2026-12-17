// Static wiring check: 8 on HEX0, remaining HEX off. No reset/buttons needed.
// LEDR0 additionally checks the local oscillator; display itself needs no clock.
module de0_cv_bringup (
    input wire CLOCK_50,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);
    reg [25:0] count = 0;
    always @(posedge CLOCK_50) count <= count + 1'b1;
    assign HEX0 = 7'b0000000;
    assign HEX1 = 7'b1111111;
    assign HEX2 = 7'b1111111;
    assign HEX3 = 7'b1111111;
    assign HEX4 = 7'b1111111;
    assign HEX5 = 7'b1111111;
    assign LEDR = {9'b0, count[25]};
endmodule
