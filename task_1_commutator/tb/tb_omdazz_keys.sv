`timescale 1ns/1ps
module tb_omdazz_keys;
    reg clk=0,other_clk=0,reset_n=0;
    always #10 clk=~clk;
    always #13 other_clk=~other_clk;
    reg [1:0] keys=2'b11;
    wire net_clk,slave_clk,slave_export;
    assign #2 slave_clk=net_clk;
    omdazz_wrapper #(.CONFIG_FILE("../data/config.mem"),.CLOCK_MASTER(1),.CLOCK_DIVIDE(10),.ENABLE_CLOCK_DIVIDER(1),.DEBOUNCE_CYCLES(8)) master (
        .CLK(clk),.RESET(reset_n),.NET_CLK_IN(1'b0),.NET_CLK_OUT(net_clk),
        .KEY(keys),.SW(2'b11),.DATA_IN(3'b0),.DATA_OUT(),.LED(),.DIG(),.SEG());
    omdazz_wrapper #(.CONFIG_FILE("../data/config.mem"),.CLOCK_MASTER(0),.CLOCK_DIVIDE(10),.ENABLE_CLOCK_DIVIDER(1),.DEBOUNCE_CYCLES(8)) slave (
        .CLK(other_clk),.RESET(reset_n),.NET_CLK_IN(slave_clk),.NET_CLK_OUT(slave_export),
        .KEY(keys),.SW(2'b11),.DATA_IN(3'b0),.DATA_OUT(),.LED(),.DIG(),.SEG());
    task automatic tick(input integer n);repeat(n) @(negedge net_clk);#3;endtask
    task automatic check_state(input integer value);
        if(master.u_network.u_top.u_commutator.state !== 5'(value) ||
           slave.u_network.u_top.u_commutator.state !== 5'(value))
            $fatal(1,"OMDAZZ button mismatch: expected=%0d master=%0d slave=%0d",value,
                   master.u_network.u_top.u_commutator.state,slave.u_network.u_top.u_commutator.state);
    endtask
    initial begin
        tick(10);reset_n=1;tick(20);check_state(0);
        keys[0]=0;tick(3);keys[0]=1;tick(20);check_state(0);
        keys[0]=0;tick(20);check_state(1);
        tick(40);check_state(1); // Holding cannot generate multiple presses.
        keys[0]=1;tick(20);
        keys[0]=0;tick(20);check_state(2);
        keys=2'b11;reset_n=0;tick(10);reset_n=1;tick(20);check_state(0);
        keys[1]=0;tick(20);check_state(12);tick(40);check_state(12);
        if(slave_export !== 0) $fatal(1,"Slave unexpectedly exports a clock");
        $display("PASS OMDAZZ KEY0/KEY1, bounce rejection, hold/rearm, both roles and external slave clock");
        $finish;
    end
    initial begin #200000;$fatal(1,"OMDAZZ keys timeout");end
endmodule
