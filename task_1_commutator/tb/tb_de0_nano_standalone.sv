`timescale 1ns/1ps
module tb_de0_nano_standalone;
    reg clk=0;
    always #10 clk=~clk;
    reg [1:0] keys=3;
    reg [3:0] sw=8;
    wire [7:0] led,seg;
    wire [3:0] dig;
    wire [2:0] tx;
    de0_nano_standalone #(.DEBOUNCE_CYCLES(2),.CONFIG_FILE("../data/config.mem")) dut (
        .CLOCK_50(clk),.KEY(keys),.SW(sw),.DATA_IN(3'b0),.DATA_OUT(tx),
        .LED(led),.SEG(seg),.DIG(dig));
    reg [3:0] seen=0;
    task ticks(input integer n); repeat(n) @(negedge clk); #1; endtask
    initial begin
        ticks(5);
        if(dig!==0) $fatal(1,"reset did not blank external display");
        sw=2; ticks(10);
        if(dut.u_top.address_bits!==2) $fatal(1,"SW polarity wrong");
        if(led[1:0]!==2) $fatal(1,"LED polarity wrong");
        keys[0]=0; ticks(12); keys[0]=1; ticks(12);
        if(dut.u_top.u_commutator.state!==1) $fatal(1,"KEY0 failed to enter DATA_RW");
        for(integer i=0;i<300000;i=i+1) begin
            @(negedge clk); #1;
            if(dig!=0) begin
                if((dig & (dig-1))!=0) $fatal(1,"multiple digits enabled");
                if(seg!==8'hfc) $fatal(1,"reset number should display zeros before first refresh");
                seen=seen|dig;
            end
        end
        if(seen!==4'hf) $fatal(1,"not all four external digits scanned");
        sw=8; ticks(5);
        if(dut.u_top.u_commutator.state!==0 || dig!==0) $fatal(1,"SW3 reset failed");
        $display("PASS DE0 standalone: buttons/reset, switch/LED polarity, common cathode scan on all four digits");
        $finish;
    end
    initial begin #10000000; $fatal(1,"timeout"); end
endmodule
