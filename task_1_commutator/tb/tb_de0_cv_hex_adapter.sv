`timescale 1ns/1ps
module tb_de0_cv_hex_adapter;
    reg clk=0,rst=1;
    always #10 clk=~clk;
    reg [7:0] seg_n=8'hff;
    reg [3:0] dig_n=4'hf;
    wire [6:0] h[0:5];
    reg [6:0] expected[0:3];
    de0_cv_hex_adapter dut(.clk(clk),.rst(rst),.seg_n(seg_n),.dig_n(dig_n),
        .HEX0(h[0]),.HEX1(h[1]),.HEX2(h[2]),.HEX3(h[3]),.HEX4(h[4]),.HEX5(h[5]));
    task tick; @(posedge clk); #1; endtask
    task check;
        for(integer i=0;i<4;i=i+1) if(h[i]!==expected[i]) $fatal(1,"HEX mapping/storage mismatch %d",i);
        if(h[4]!==7'h7f || h[5]!==7'h7f) $fatal(1,"unused left pair not off");
    endtask
    initial begin
        for(integer i=0;i<4;i=i+1) expected[i]=7'h7f;
        tick(); check(); rst=0;
        // Every segment including DP: only its corresponding physical pin changes.
        for(integer d=0;d<4;d=d+1) begin
            for(integer b=0;b<8;b=b+1) begin
                @(negedge clk); dig_n=~(4'b1<<d); seg_n=~(8'b1<<b);
                expected[d]=7'h7f;
                if(b>0) expected[d][7-b]=0;
                tick(); check();
            end
        end
        // Invalid selection must not write a random HEX digit.
        @(negedge clk); dig_n=4'b1100; seg_n=0;
        tick(); check();
        @(negedge clk); rst=1;
        for(integer i=0;i<4;i=i+1) expected[i]=7'h7f;
        #1; check();
        $display("PASS DE0-CV HEX: all segments/digits, DP ignored, retained values, reset and unused pair");
        $finish;
    end
endmodule
