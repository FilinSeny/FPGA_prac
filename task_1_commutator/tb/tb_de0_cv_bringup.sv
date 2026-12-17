`timescale 1ns/1ps
module tb_de0_cv_bringup;
    reg clk=0;
    wire [9:0] led;
    wire [6:0] h[0:5];
    de0_cv_bringup dut(.CLOCK_50(clk),.LEDR(led),.HEX0(h[0]),.HEX1(h[1]),
        .HEX2(h[2]),.HEX3(h[3]),.HEX4(h[4]),.HEX5(h[5]));
    initial begin
        #100;
        if(h[0]!==0) $fatal(1,"static 8 must work even without clock");
        for(integer i=1;i<6;i=i+1) if(h[i]!==7'h7f) $fatal(1,"other digits must be off");
        dut.count=26'h1ffffff;
        #10;clk=1;#1;
        if(led!==10'b1 || h[0]!==0) $fatal(1,"LED heartbeat or static digit failed");
        $display("PASS DE0-CV bringup: constant eight without clock, unused HEX off, LED heartbeat");
        $finish;
    end
endmodule
