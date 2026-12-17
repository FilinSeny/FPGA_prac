`timescale 1ns/1ps
module tb_external_seven_seg;
    reg clk=0, rst=1;
    always #10 clk=~clk;
    reg [7:0] seg_n=8'hff;
    reg [3:0] dig_n=4'hf;
    wire [7:0] seg[0:3];
    wire [3:0] dig[0:3];
    genvar g;
    generate for(g=0;g<4;g=g+1) begin: variants
        external_seven_seg_adapter #(.SEG_ACTIVE_LOW(g/2),.DIG_ACTIVE_LOW(g%2)) dut (
            .clk(clk),.rst(rst),.seg_n(seg_n),.dig_n(dig_n),.SEG(seg[g]),.DIG(dig[g]));
    end endgenerate
    task tick; @(posedge clk); #1; endtask
    task check_off;
        for(integer v=0;v<4;v=v+1)
            if(dig[v] !== ((v%2) ? 4'hf : 4'h0)) $fatal(1,"digits not off, variant %d",v);
    endtask
    initial begin
        tick(); check_off();
        @(negedge clk); rst=0;
        for(integer d=0;d<4;d=d+1) begin
            @(negedge clk); dig_n=~(4'b1<<d);
            tick(); check_off();
            for(integer s=0;s<8;s=s+1) begin
                @(negedge clk); seg_n=~(8'b1<<s);
                tick();
                for(integer v=0;v<4;v=v+1) begin
                    if(seg[v] !== ((v/2) ? seg_n : ~seg_n)) $fatal(1,"segment polarity");
                    if(dig[v] !== ((v%2) ? dig_n : ~dig_n)) $fatal(1,"digit polarity/order");
                end
            end
        end
        @(negedge clk); dig_n=4'b1100;
        tick(); tick(); check_off();
        @(negedge clk); rst=1;
        tick(); check_off();
        $display("PASS external display: four polarity combinations, every segment/digit, blanking and invalid selection");
        $finish;
    end
    initial begin #20000; $fatal(1,"timeout"); end
endmodule
