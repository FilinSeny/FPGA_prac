`timescale 1ns/1ps
module divider_check #(parameter integer DIVIDE=1, parameter bit ENABLE=1)(input wire local_clk, output reg done=0);
    wire net_clk, exported;
    clock_divider #(.DIVIDE(DIVIDE), .ENABLE(ENABLE)) dut (
        .clk_in(local_clk), .clk_out(net_clk));
    assign exported=net_clk;
    localparam integer EFFECTIVE_DIVIDE=ENABLE ? DIVIDE : 1;
    time previous_rise, rise_time;
    integer i;
    localparam integer HIGH_NS = EFFECTIVE_DIVIDE==1 ? 10 : 20*(EFFECTIVE_DIVIDE/2);
    initial begin
        for(i=0;i<5;i=i+1) begin
            @(posedge net_clk);
            rise_time=$time;
            if(i>0 && $time-previous_rise != 20*EFFECTIVE_DIVIDE)
                $fatal(1,"divide=%0d wrong period",DIVIDE);
            previous_rise=$time;
            #1;
            if(exported !== 1'b1) $fatal(1,"export high mismatch");
            @(negedge net_clk);
            if($time-rise_time != HIGH_NS) $fatal(1,"divide=%0d wrong high time",DIVIDE);
            #1;
            if(exported !== 1'b0) $fatal(1,"export low mismatch");
        end
        done=1;
    end

endmodule
module tb_network_clock;
    reg clk=0, external_clk=0;
    always #10 clk=~clk;
    always #37 external_clk=~external_clk;
    wire [6:0] done;
    divider_check #(1) c1(clk,done[0]);
    divider_check #(2) c2(clk,done[1]);
    divider_check #(3) c3(clk,done[2]);
    divider_check #(5) c5(clk,done[3]);
    divider_check #(10) c10(clk,done[4]);
    divider_check #(50) c50(clk,done[5]);
    divider_check #(.DIVIDE(10),.ENABLE(0)) disabled(clk,done[6]);
    wire slave_clk, slave_export;
    network_clock #(.CLOCK_MASTER(0),.CLOCK_DIVIDE(50)) slave (
        .clk_local(clk),.clk_external(external_clk),.clk_network(slave_clk),.clk_export(slave_export));
    always @(posedge external_clk or negedge external_clk) begin
        #1;
        if(slave_clk !== external_clk || slave_export !== 0)
            $fatal(1,"slave must consume external clock without division");
    end
    initial begin
        wait(&done);
        $display("PASS standalone divider ENABLE=0, bypass, /2, /3, /5, /10, /50, duty cycle and slave bypass");
        $finish;
    end
    initial begin #20000; $fatal(1,"clock test timeout"); end
endmodule
