`timescale 1ns/1ps
module tb_three_fpga_demo;
    reg clk=0, reset_n=0;
    always #10 clk=~clk;
    wire net_clk;
    reg [1:0] k1=3,k2=3,k3=3,s1=0,s2=0,s3=0;
    wire [2:0] t1,t2,t3;
    wire [2:0] r1={2'b0,t2[0]}, r2={1'b0,t3[0],t1[0]}, r3={2'b0,t2[1]};
    omdazz_wrapper #(.CLOCK_MASTER(1),.CLOCK_DIVIDE(10),.DEBOUNCE_CYCLES(2),
        .CONFIG_FILE("../tb/data/chain3/node1/config.mem"),.ROUTE_FILE("../tb/data/chain3/node1/routes.mem")) n1 (
        .CLK(clk),.RESET(reset_n),.KEY(k1),.SW(~s1),.NET_CLK_IN(1'b0),.NET_CLK_OUT(net_clk),
        .DATA_IN(r1),.DATA_OUT(t1),.LED(),.SEG(),.DIG());
    de0_cv_wrapper #(.CLOCK_MASTER(0),.CLOCK_DIVIDE(10),.DEBOUNCE_CYCLES(2),
        .CONFIG_FILE("../tb/data/chain3/node2/config.mem"),.ROUTE_FILE("../tb/data/chain3/node2/routes.mem")) n2 (
        .CLOCK_50(clk),.RESET_N(reset_n),.KEY(k2),.SW(s2),.NET_CLK_IN(net_clk),.NET_CLK_OUT(),
        .DATA_IN(r2),.DATA_OUT(t2),.LEDR(),.HEX0(),.HEX1(),.HEX2(),.HEX3(),.HEX4(),.HEX5());
    omdazz_wrapper #(.CLOCK_MASTER(0),.CLOCK_DIVIDE(10),.DEBOUNCE_CYCLES(2),
        .CONFIG_FILE("../tb/data/chain3/node3/config.mem"),.ROUTE_FILE("../tb/data/chain3/node3/routes.mem")) n3 (
        .CLK(clk),.RESET(reset_n),.KEY(k3),.SW(~s3),.NET_CLK_IN(net_clk),.NET_CLK_OUT(),
        .DATA_IN(r3),.DATA_OUT(t3),.LED(),.SEG(),.DIG());
    task ticks(input integer n);repeat(n)@(negedge net_clk);#1;endtask
    task press(input integer node_id,input integer key_id);
        if(node_id==0 || node_id==1)k1[key_id]=0;
        if(node_id==0 || node_id==2)k2[key_id]=0;
        if(node_id==0 || node_id==3)k3[key_id]=0;
        ticks(10);
        k1=3;k2=3;k3=3;ticks(10);
    endtask
    task enter_listen;press(0,1);press(0,0);endtask
    task manual_packet(input integer node_id,input reg[1:0] dst,input reg[1:0] data);
        press(node_id,0);
        if(node_id==1)s1=dst;else s3=dst;
        press(node_id,0);
        if(node_id==1)s1=data;else s3=data;
        press(node_id,0);ticks(120);
    endtask
    initial begin
        ticks(5);reset_n=1;ticks(10);
        if(n1.u_network.u_top.u_commutator.my_addr!==1 ||
           n2.u_network.u_top.u_commutator.my_addr!==2 ||
           n3.u_network.u_top.u_commutator.my_addr!==3) $fatal(1,"firmware addresses wrong");
        if(n2.u_network.u_top.u_commutator.addr_tab.ram[3]!==2) $fatal(1,"boot transit route absent");
        enter_listen();
        manual_packet(1,3,1);
        if(n3.u_network.u_top.u_commutator.packet_processor.stored_packet!==12'hcb6)
            $fatal(1,"1 -> 2 -> 3 failed");
        if(n2.u_network.u_top.u_commutator.packet_processor.stored_flag!==0)
            $fatal(1,"transit packet stored as local");
        manual_packet(3,1,2);
        if(n1.u_network.u_top.u_commutator.packet_processor.stored_packet!==12'hd9a)
            $fatal(1,"3 -> 2 -> 1 failed");
        manual_packet(1,2,3);
        if(n2.u_network.u_top.u_commutator.packet_processor.stored_packet!==12'hcae)
            $fatal(1,"1 -> 2 local delivery failed");
        // Edit the middle route using the real buttons, then reset all nodes.
        press(0,1);ticks(20);
        press(2,0);press(2,0);s2=3;press(2,0);s2=1;press(2,0);
        if(n2.u_network.u_top.u_commutator.addr_tab.ram[3]!==1) $fatal(1,"manual RAM edit failed");
        reset_n=0;ticks(5);reset_n=1;ticks(10);
        if(n2.u_network.u_top.u_commutator.addr_tab.ram[3]!==2) $fatal(1,"reset lost preset routes");
        enter_listen();manual_packet(1,3,2);
        if(n3.u_network.u_top.u_commutator.packet_processor.stored_packet!==12'hcba)
            $fatal(1,"forwarding after reset failed");
        $display("PASS three FPGA demo: addresses 1/2/3, mixed OMDAZZ/DE0-CV, bidirectional transit, local delivery, UI edit and reset restore");$finish;
    end
    initial begin #1000000;$fatal(1,"demo timeout");end
endmodule
