`timescale 1ns/1ps
module tb_de0_cv_network;
    reg clk=0, reset_n=0, connected=1;
    always #10 clk=~clk;
    wire net_clk;
    wire slave_clk=connected ? net_clk : 1'b0;
    reg [1:0] keys=3;
    reg [2:0] rx=0;
    wire [9:0] master_led,slave_led;
    wire [2:0] tx;
    wire [6:0] h[0:5];
    de0_cv_wrapper #(.CLOCK_MASTER(1),.CLOCK_DIVIDE(10),.DEBOUNCE_CYCLES(2),
        .CONFIG_FILE("../data/config.mem")) master (
        .CLOCK_50(clk),.RESET_N(reset_n),.KEY(2'b11),.SW(2'b0),.NET_CLK_IN(1'b0),
        .NET_CLK_OUT(net_clk),.DATA_IN(3'b0),.DATA_OUT(),.LEDR(master_led),
        .HEX0(),.HEX1(),.HEX2(),.HEX3(),.HEX4(),.HEX5());
    // Deliberately different divisor: must not divide incoming clock on a slave.
    de0_cv_wrapper #(.CLOCK_MASTER(0),.CLOCK_DIVIDE(999),.DEBOUNCE_CYCLES(2),
        .CONFIG_FILE("../data/config.mem")) dut (
        .CLOCK_50(clk),.RESET_N(reset_n),.KEY(keys),.SW(2'b10),.NET_CLK_IN(slave_clk),
        .NET_CLK_OUT(),.DATA_IN(rx),.DATA_OUT(tx),.LEDR(slave_led),
        .HEX0(h[0]),.HEX1(h[1]),.HEX2(h[2]),.HEX3(h[3]),.HEX4(h[4]),.HEX5(h[5]));
    integer slave_rises=0, saved_rises, display_count;
    time previous_edge;
    reg [11:0] frame, last_frame;
    always @(posedge dut.u_network.clk_network) slave_rises=slave_rises+1;
    task ticks(input integer n); repeat(n) @(negedge net_clk); #1;endtask
    task press(input integer key_index);
        keys[key_index]=0;ticks(10);keys[key_index]=1;ticks(10);
    endtask
    task send_frame(input reg [11:0] word);
        for(integer b=11;b>=0;b=b-1) begin @(negedge net_clk);#1;rx[0]=word[b];end
        @(negedge net_clk);#1;rx[0]=0;ticks(12);
    endtask
    initial begin
        ticks(5);previous_edge=$time;ticks(1);
        if($time-previous_edge!=200) $fatal(1,"master clock period/reset mismatch");
        reset_n=1;ticks(10);
        if(master_led[9]!==1 || slave_led[9]!==0) $fatal(1,"role LEDs wrong");
        if(dut.u_network.u_top.address_bits!==2'b10) $fatal(1,"native switches inverted");
        press(1);press(0);
        if(dut.u_network.u_top.u_commutator.state!==5) $fatal(1,"slave failed to enter LISTEN");
        for(integer payload=1;payload<=3;payload=payload+1) begin
            frame=12'hd02 | (dut.u_network.u_top.u_commutator.my_addr<<4) | (payload<<2);
            send_frame(frame);
            if(dut.u_network.u_top.u_commutator.packet_processor.stored_packet!==frame ||
               !dut.u_network.u_top.u_commutator.packet_processor.stored_flag)
                $fatal(1,"slave did not store emulator packet %h",frame);
            last_frame=frame;
        end
        send_frame(12'hfff);
        if(dut.u_network.u_top.u_commutator.packet_processor.stored_packet!==last_frame)
            $fatal(1,"FFF overwrote slave buffer");
        // Stop only external clock. Core must stop while local display keeps scanning.
        @(negedge net_clk);#1;connected=0;
        saved_rises=slave_rises;display_count=dut.u_network.display.cnt;
        repeat(30) @(negedge clk);#1;
        if(slave_rises!=saved_rises) $fatal(1,"slave used local clock for core");
        if(dut.u_network.display.cnt==display_count) $fatal(1,"display incorrectly needs external clock");
        if(dut.u_network.clk_network!==0) $fatal(1,"slave clock not passed through");
        $display("PASS DE0-CV network: master divider, slave external clock, controls, 3 packets overwrite buffer, FFF rejected, local display clock");
        $finish;
    end
    initial begin #100000;$fatal(1,"network timeout");end
endmodule
