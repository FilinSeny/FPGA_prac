`timescale 1ns/1ps
module tb_ram_boot_routes;
    reg clk=0,rst=0,we=0;
    always #5 clk=~clk;
    reg [1:0] addr=3,data=0;
    wire [1:0] out,my_addr;
    wire valid;
    ram #(.CONFIG_FILE("../tb/data/chain3/node1/config.mem"),
          .ROUTE_FILE("../tb/data/chain3/node1/routes.mem")) dut (
        .clk(clk),.rst(rst),.we(we),.addr(addr),.data_in(data),.data_out(out),.loopback(my_addr),.valid(valid));
    task tick;@(posedge clk);#1;endtask
    initial begin
        #1;if(my_addr!==1 || out!==1) $fatal(1,"power-up route ROM failed");
        @(negedge clk);we=1;data=2;tick();
        @(negedge clk);we=0;#1;if(out!==2 || !valid) $fatal(1,"route not writable");
        @(negedge clk);rst=1;we=1;data=3;tick();
        if(out!==1 || valid) $fatal(1,"reset did not restore firmware routes");
        @(negedge clk);rst=0;we=0;addr=0;#1;if(out!==0) $fatal(1,"unused route changed");
        addr=1;we=1;data=3;tick();
        if(out!==1 || my_addr!==1) $fatal(1,"own address overwritten");
        $display("PASS route ROM: power-up, runtime edit, reset restoration and own-address protection");$finish;
    end
endmodule
