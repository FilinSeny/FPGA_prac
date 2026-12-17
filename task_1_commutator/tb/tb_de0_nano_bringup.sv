`timescale 1ns/1ps
module tb_de0_nano_bringup;
    reg clk=0;
    always #10 clk=~clk;
    reg [1:0] keys=3;
    reg [3:0] sw=2;
    wire [7:0] led,seg;
    wire [3:0] dig;
    de0_nano_bringup #(.STEP_CYCLES(2)) dut (
        .CLOCK_50(clk),.KEY(keys),.SW(sw),.LED(led),.SEG(seg),.DIG(dig));
    reg [3:0] seen_digits=0;
    reg [7:0] seen_segments=0;
    reg [4:0] frozen;
    task ticks(input integer n); repeat(n) @(negedge clk); #1; endtask
    task check_scan(input reg [15:0] number);
        reg [3:0] seen;
        reg [7:0] expected;
        integer elapsed;
        begin
            elapsed=0;
            while(dut.u_scan.r_number !== number && elapsed<500000) begin
                ticks(1); elapsed=elapsed+1;
            end
            if(elapsed==500000) $fatal(1,"number refresh failed");
            // Let the segment adapter settle after the number refresh.
            ticks(3); seen=0;
            for(integer n=0;n<300000;n=n+1) begin
                ticks(1);
                if(dig!=0) begin
                    if(number==16'h8888) expected=8'hfe;
                    else case(dig)
                        4'b0001:expected=8'h66;
                        4'b0010:expected=8'hf2;
                        4'b0100:expected=8'hda;
                        4'b1000:expected=8'h60;
                        default:$fatal(1,"invalid scan digit");
                    endcase
                    if(seg!==expected) $fatal(1,"wrong number or digit order: DIG=%h SEG=%h",dig,seg);
                    seen|=dig;
                end
            end
            if(seen!==4'hf) $fatal(1,"scan missed digit");
        end
    endtask
    initial begin
        for(integer i=0;i<150;i=i+1) begin
            ticks(1);
            if(dig!=0) begin
                if((dig&(dig-1))!=0 || seg==0 || (seg&(seg-1))!=0) $fatal(1,"walking test not one-hot");
                seen_digits|=dig; seen_segments|=seg;
            end
        end
        if(seen_digits!==4'hf || seen_segments!==8'hff) $fatal(1,"walking test missed lines");
        sw[2]=1; ticks(3); frozen=dut.test_index; ticks(8);
        if(dut.test_index!==frozen) $fatal(1,"SW2 did not freeze walking position");
        sw[3]=1; keys=0; ticks(2);
        if(dig!==0 || led[3:2]!==2'b11) $fatal(1,"reset/key display failed");
        dut.heartbeat=26'h1ffffff;
        ticks(1);
        if(led[0]!==1) $fatal(1,"heartbeat stopped during reset");
        sw=0; check_scan(16'h8888);
        sw=1; check_scan(16'h1234);
        $display("PASS DE0 bringup: walking segments/digits, freeze, reset blanking, heartbeat, keys, 8888 and 1234 orientation");
        $finish;
    end
    initial begin #40000000; $fatal(1,"timeout"); end
endmodule
