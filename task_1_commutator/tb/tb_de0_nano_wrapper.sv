`timescale 1ns/1ps
module tb_de0_nano_wrapper;
    reg clk=0;
    always #10 clk=~clk;
    reg [3:0] sw=0;
    wire network_clk;
    wire [7:0] leds;
    wire [2:0] tx;
    de0_nano_wrapper #(.CLOCK_DIVIDE(10),.ENABLE_CLOCK_DIVIDER(1),.CONFIG_FILE("../data/config.mem"),.DEBOUNCE_CYCLES(2)) dut (
        .CLOCK_50(clk),.KEY(2'b11),.SW(sw),.NET_CLK_IN(1'b0),
        .NET_CLK_OUT(network_clk),.DATA_IN(3'b0),.DATA_OUT(tx),
        .LED(leds),.SEG(),.DIG());
    time edge_time;
    task tick(input integer n);
        repeat(n) @(negedge network_clk);
        #1;
    endtask
    initial begin
        sw=4'b1000;
        tick(5);
        if(dut.u_network.u_top.u_commutator.state !== 0) $fatal(1,"reset did not reach core");
        // Master clock must continue while reset is asserted.
        edge_time=$time;
        tick(1);
        if($time-edge_time != 200) $fatal(1,"reset stopped the network clock");
        sw=4'b0010;
        tick(10);
        if(dut.u_network.u_top.address_bits !== 2'b10) $fatal(1,"DE0 SW polarity wrong");
        if(leds[7:6] !== 2'b10 || leds[1:0] !== 2'b10) $fatal(1,"DE0 LED polarity wrong");
        if(tx !== 0) $fatal(1,"idle TX not zero");
        $display("PASS DE0 reset, SW/LED polarity, free-running master clock, idle TX");
        $finish;
    end
    initial begin #20000; $fatal(1,"DE0 timeout"); end
endmodule
