// Legacy scanned active-low a..g,dp -> independent active-low DE0-CV HEX pins.
// HEX bit 0=a, 6=g; HEX0 is rightmost. Extra left pair HEX5/4 stays off.
module de0_cv_hex_adapter (
    input wire clk, rst,
    input wire [7:0] seg_n,
    input wire [3:0] dig_n,
    output logic [6:0] HEX0, HEX1, HEX2, HEX3,
    output wire [6:0] HEX4, HEX5
);
    initial begin
        HEX0 = 7'h7f; HEX1 = 7'h7f; HEX2 = 7'h7f; HEX3 = 7'h7f;
    end
    wire [6:0] segments = {seg_n[1], seg_n[2], seg_n[3], seg_n[4],
                           seg_n[5], seg_n[6], seg_n[7]};
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            HEX0 <= 7'h7f; HEX1 <= 7'h7f;
            HEX2 <= 7'h7f; HEX3 <= 7'h7f;
        end else begin
            case (dig_n)
                4'b1110: HEX0 <= segments;
                4'b1101: HEX1 <= segments;
                4'b1011: HEX2 <= segments;
                4'b0111: HEX3 <= segments;
                default: begin end
            endcase
        end
    end
    assign HEX4 = 7'h7f;
    assign HEX5 = 7'h7f;
endmodule
