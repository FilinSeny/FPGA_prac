`timescale 1ns/1ps
module tb_slow_network;
    reg clk50=0, divider_done=0;
    // Stop only this test stimulus after measuring the real /10,000,000 divider.
    always begin
        wait(!divider_done);
        #10; clk50=~clk50;
    end
    wire distributed;
    network_clock #(.CLOCK_MASTER(1),.CLOCK_DIVIDE(10000000)) master (
        .clk_local(clk50),.clk_external(1'b0),.clk_network(),.clk_export(distributed));
    wire [2:0] slave_clk;
    genvar i;
    generate for(i=0;i<3;i=i+1) begin : slaves
        network_clock #(.CLOCK_MASTER(0),.CLOCK_DIVIDE(10000000)) slave (
            .clk_local(1'b0),.clk_external(distributed),.clk_network(slave_clk[i]),.clk_export());
    end endgenerate
    time first_rise;
    initial begin
        @(posedge distributed);first_rise=$time;
        @(negedge distributed);
        if($time-first_rise!=100000000) $fatal(1,"5 Hz high interval mismatch");
        @(posedge distributed);
        if($time-first_rise!=200000000) $fatal(1,"5 Hz period mismatch");
        #1;if(slave_clk!==3'b111) $fatal(1,"Slave clocks must not divide again");
        divider_done=1;
        $display("PASS real 50 MHz / 10000000 = 5 Hz, all three slave clocks follow");
    end
    // Independent 5 Hz stimulus tests button latency without 100M fast-clock events.
    reg slow_clk=0,rst=1,key=0;
    always #100000000 slow_clk=~slow_clk;
    wire press;
    integer pulses=0;
    key_handler #(.KEY_NUM(1),.DEBOUNCE_CYCLES(4),.ACTIVE_LOW(0)) filter (
        .clk(slow_clk),.rst(rst),.keys(key),.key_press(press));
    always @(posedge slow_clk) if(!rst && press) pulses=pulses+1;
    task automatic ticks(input integer n);repeat(n) @(negedge slow_clk);endtask
    initial begin
        ticks(2);rst=0;ticks(2);
        key=1;ticks(2);key=0;ticks(8);
        if(pulses!=0) $fatal(1,"2-cycle glitch passed 4-cycle filter");
        key=1;ticks(10);
        if(pulses!=1) $fatal(1,"4-cycle filter did not generate one pulse");
        ticks(10);if(pulses!=1) $fatal(1,"Held button repeated");
        key=0;ticks(8);key=1;ticks(10);
        if(pulses!=2) $fatal(1,"Button failed to rearm");
        wait(divider_done);
        $display("PASS 5 Hz button input: 4-cycle filtering, short glitch, hold and rearm");
        $finish;
    end
    initial begin #20000000000;$fatal(1,"Slow network timeout");end
endmodule
