`timescale 1ns/1ps
module tb_de0_cv_standalone;
    reg clk=0,reset_n=0;
    always #10 clk=~clk;
    reg [1:0] keys=3,sw=2;
    wire [9:0] led;
    wire [6:0] h[0:5];
    wire [2:0] tx;
    de0_cv_standalone #(.DEBOUNCE_CYCLES(2),.CONFIG_FILE("../data/config.mem")) dut (
        .CLOCK_50(clk),.RESET_N(reset_n),.KEY(keys),.SW(sw),.DATA_IN(3'b0),.DATA_OUT(tx),
        .LEDR(led),.HEX0(h[0]),.HEX1(h[1]),.HEX2(h[2]),.HEX3(h[3]),.HEX4(h[4]),.HEX5(h[5]));
    task ticks(input integer n); repeat(n) @(negedge clk); #1; endtask
    initial begin
        ticks(5);reset_n=1;ticks(10);
        if(dut.u_top.address_bits!==2 || led[1:0]!==2) $fatal(1,"SW/LED polarity wrong");
        keys[0]=0;ticks(12);keys[0]=1;ticks(12);
        if(dut.u_top.u_commutator.state!==1) $fatal(1,"KEY0 failed");
        ticks(300000);
        for(integer i=0;i<4;i=i+1) if(h[i]!==7'h40) $fatal(1,"HEX must display initial zero on all digits");
        if(h[4]!==7'h7f || h[5]!==7'h7f) $fatal(1,"extra digits not off");
        reset_n=0;ticks(5);
        if(dut.u_top.u_commutator.state!==0) $fatal(1,"RESET_N failed");
        for(integer i=0;i<4;i=i+1) if(h[i]!==7'h7f) $fatal(1,"reset did not blank HEX");
        $display("PASS DE0-CV standalone: local clock, active-low keys/reset, SW/LED polarity, four physical HEX");
        $finish;
    end
    initial begin #10000000;$fatal(1,"timeout");end
endmodule
