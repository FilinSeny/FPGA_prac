`timescale 1ns/1ps
module tb_txrx_headers;
    reg clk=0;
    always #10 clk=~clk;
    reg rst=1,enable=0;
    reg [2:0] data_in=0;
    wire [2:0] data_out;
    wire stored_valid;
    txrx #(.FIFO_DEPTH(8),.DEBOUNCE_CYCLES(2)) dut (
        .clk(clk),.rst(rst),.enable(enable),.keys(2'b00),.sw(2'b00),
        .data_in(data_in),.my_addr(2'd3),.port(2'd0),
        .data_out(data_out),.stoped(),.disp_data(),.stored_valid(stored_valid),.dst_addr());
    reg allow_good=0;
    reg [11:0] expected_good=0,last_good=0;
    integer writes[0:2];
    integer port_index,case_index,before_count,total=0;
    reg [11:0] bad;
    localparam [11:0] BASE={3'b110,2'd1,1'b0,2'd3,2'd1,2'b10};
    genvar i;
    generate for(i=0;i<3;i=i+1) begin : monitor
        initial writes[i]=0;
        always @(posedge clk) begin
            if(!rst && dut.port_gen[i].u_rx_fifo.push) begin
                if(!allow_good || dut.rx_packet[i] !== expected_good)
                    $fatal(1,"Malformed frame entered RX FIFO[%0d]: %03h",i,dut.rx_packet[i]);
                writes[i]=writes[i]+1;
            end
        end
    end endgenerate
    always @(posedge clk) begin
        #1;
        if(!rst && !allow_good && dut.stored_packet !== last_good)
            $fatal(1,"Rejected traffic changed storage: got=%03h expected=%03h",dut.stored_packet,last_good);
    end
    task automatic send(input integer port_number,input [11:0] value);
        integer b;
        for(b=11;b>=0;b=b-1) begin
            @(negedge clk);data_in=0;data_in[port_number]=value[b];
        end
        @(negedge clk);data_in=0;
    endtask
    initial begin
        $dumpfile("tb_txrx_headers.vcd");$dumpvars(0,tb_txrx_headers);
        repeat(5) @(negedge clk);rst=0;enable=1;
        repeat(10) @(negedge clk);
        for(port_index=0;port_index<3;port_index=port_index+1) begin
            for(case_index=0;case_index<8;case_index=case_index+1) begin
                before_count=writes[port_index];
                case(case_index)
                    0: bad=12'hfff;
                    1: bad=BASE ^ 12'h800; // First header bit.
                    2: bad=BASE ^ 12'h400; // Second header bit.
                    3: bad=BASE ^ 12'h200; // Third header bit.
                    4: bad=BASE ^ 12'h040; // Reserved bit [6].
                    5: bad=BASE ^ 12'h002; // Trailer bit [1].
                    6: bad=BASE ^ 12'h001; // Trailer bit [0].
                    default: bad=12'hfff;
                endcase
                if(case_index==7) begin
                    @(negedge clk);data_in[port_index]=1;
                    repeat(64) @(negedge clk);data_in=0; // Stuck-high line.
                end else send(port_index,bad);
                repeat(80) @(negedge clk);
                if(writes[port_index]!=before_count) $fatal(1,"Invalid frame was enqueued");
                // Prove receiver recovers and accepts a valid frame after noise.
                expected_good={3'b110,2'd1,1'b0,2'd3,2'(case_index),2'b10};
                allow_good=1;
                send(port_index,expected_good);
                repeat(80) @(negedge clk);
                if(writes[port_index]!=before_count+1 || stored_valid!==1 ||
                   dut.stored_packet !== expected_good)
                    $fatal(1,"Valid recovery frame failed: port=%0d case=%0d",port_index,case_index);
                last_good=expected_good;allow_good=0;
                total=total+1;
                $display("PASS port=%0d malformed_case=%0d discarded before FIFO; valid packet recovered",port_index,case_index);
            end
        end
        // A non-local destination with port=0 blocks arbitration. Fill RX FIFO[2]
        // with eight valid frames, then verify invalid frames are still consumed.
        expected_good={3'b110,2'd1,1'b0,2'd2,2'd2,2'b10};
        allow_good=1;
        for(case_index=0;case_index<8;case_index=case_index+1) begin
            send(2,expected_good);
            repeat(40) @(negedge clk);
        end
        allow_good=0;
        if(dut.rx_full[2] !== 1) $fatal(1,"Failed to fill RX FIFO[2]");
        before_count=writes[2];
        send(2,12'hfff);
        repeat(80) @(negedge clk);
        if(dut.rx_valid[2] !== 0 || writes[2]!=before_count)
            $fatal(1,"Malformed frame blocked receiver or entered a full RX FIFO");
        send(2,expected_good);
        repeat(80) @(negedge clk);
        if(dut.rx_valid[2] !== 1 || dut.rx_ready[2] !== 0 ||
           dut.rx_packet[2] !== expected_good || writes[2]!=before_count)
            $fatal(1,"Valid-frame backpressure was lost with a full RX FIFO");
        $display("PASS full FIFO: invalid frame discarded, next valid frame held by backpressure");
        if(data_out !== 0) $fatal(1,"Unexpected transit TX");
        $display("ALL HEADER TESTS PASSED: %0d invalid scenarios + %0d valid recovery frames",total,total);
        $finish;
    end
    initial begin #2000000;$fatal(1,"HEADER TEST TIMEOUT");end
endmodule
