`timescale 1ns/1ps
module tb_display_cdc;
    reg clk=0,reset_n=0;
    always #10 clk=~clk;
    reg [1:0] key=2'b11;
    wire net;
    wire [3:0] dig;
    reg [3:0] seen=0;
    network_top #(.CLOCK_MASTER(1),.CLOCK_DIVIDE(10),.DEBOUNCE_CYCLES(4)) dut (
        .CLK_LOCAL(clk),.CLK_EXTERNAL(1'b0),.CLK_EXPORT(net),.RESET(reset_n),
        .KEY(key),.SW(2'b11),.DATA_IN(3'b0),.DATA_OUT(),.LED(),.SEG(),.DIG(dig));
    initial begin
        repeat(6) @(negedge net); reset_n=1;
        repeat(10) @(negedge net); key[0]=0;
        repeat(20) @(negedge net); key[0]=1;
        repeat(30) @(negedge net);
        if(dut.u_top.u_commutator.state !== 5'd1 || dut.display_local !== 16'h0100)
            $fatal(1,"Slow state did not reach local display snapshot");
        repeat(500000) begin
            @(negedge clk);
            seen=seen | ~dig;
        end
        if(seen !== 4'b1111 || dut.display.r_number !== 16'h0100)
            $fatal(1,"Fast display scan/snapshot transfer failed");
        $display("PASS acknowledged display snapshot, all four digits scanned by local clock");
        $finish;
    end
    initial begin #20000000;$fatal(1,"Display CDC timeout");end
endmodule
