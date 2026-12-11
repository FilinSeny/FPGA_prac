`timescale 1ns/1ps
module tb_display_divided;
    reg clk=0,rst=1;
    always #500 clk=~clk; // 1 MHz, the wrapper's lowest supported frequency.
    wire [7:0] seg;
    wire [3:0] dig;
    reg [3:0] seen=0;
    seven_seg_disp #(.clk_mhz(1)) dut (
        .clk(clk),.rst(rst),.number(16'h1234),.dots(4'b0),.abcdefgh(seg),.digit(dig));
    initial begin
        repeat(4) @(negedge clk);
        rst=0;
        repeat(35000) begin
            @(negedge clk);
            if((^seg) === 1'bx || (^dig) === 1'bx) $fatal(1,"unknown display pins at 1 MHz");
            seen=seen | ~dig;
        end
        if(seen !== 4'b1111) $fatal(1,"scan stuck at 1 MHz: seen=%b",seen);
        $display("PASS all four display digits scan at 1 MHz");
        $finish;
    end
    initial begin #40000000; $fatal(1,"display timeout"); end
endmodule
