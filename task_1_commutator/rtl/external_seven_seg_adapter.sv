// Board-only boundary. Input: legacy active-low {a,b,c,d,e,f,g,dp},
// active-low digits with bit 0 = rightmost. Default: common cathode + NPN.
module external_seven_seg_adapter #(
    parameter bit SEG_ACTIVE_LOW = 1'b0,
    parameter bit DIG_ACTIVE_LOW = 1'b0
) (
    input wire clk, rst,
    input wire [7:0] seg_n,
    input wire [3:0] dig_n,
    output wire [7:0] SEG,
    output wire [3:0] DIG
);
    reg [7:0] segments = 8'hff;
    reg [3:0] digit = 4'hf;
    reg enabled = 1'b0;
    always @(posedge clk) begin
        if (rst) begin
            segments <= 8'hff;
            digit <= 4'hf;
            enabled <= 1'b0;
        end else begin
            segments <= seg_n;
            digit <= dig_n;
            // One clock with all digits off when changing selected digit.
            enabled <= (dig_n == digit) && ((dig_n == 4'b1110) || (dig_n == 4'b1101) ||
                       (dig_n == 4'b1011) || (dig_n == 4'b0111));
        end
    end
    assign SEG = SEG_ACTIVE_LOW ? segments : ~segments;
    wire [3:0] digit_on = enabled ? ~digit : 4'b0000;
    assign DIG = DIG_ACTIVE_LOW ? ~digit_on : digit_on;
endmodule
