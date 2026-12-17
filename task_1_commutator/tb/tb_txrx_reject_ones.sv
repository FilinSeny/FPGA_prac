`timescale 1ns/1ps

// Regression specification: a malformed FFF frame on physical input #3 must
// not populate or overwrite local storage. Current RTL is expected to FAIL.
module tb_txrx_reject_ones;
    localparam [11:0] GOOD_PACKET = {3'b110,2'd1,1'b0,2'd3,2'd1,2'b10};
    reg clk=0;
    always #10 clk=~clk;
    reg rst=1, enable=0;
    reg [2:0] data_in=0;
    wire [2:0] data_out;
    wire stored_valid, stoped;
    wire [15:0] disp_data;
    wire [1:0] dst_addr;
    txrx #(.MSG_SIZE(12),.FIFO_DEPTH(8),.DEBOUNCE_CYCLES(2)) dut (
        .clk(clk),.rst(rst),.enable(enable),.keys(2'b00),.sw(2'b00),
        .data_in(data_in),.my_addr(2'd3),.port(2'd0),
        .data_out(data_out),.stoped(stoped),.disp_data(disp_data),
        .stored_valid(stored_valid),.dst_addr(dst_addr)
    );
    integer errors=0;
    reg guard=0, expected_valid=0, case_failed=0;
    reg [11:0] expected_buffer=0;

    // Observe actual buffer continuously, including short-lived corruptions.
    always @(posedge clk) begin
        #1;
        if(guard && !rst && !case_failed) begin
            if(stored_valid !== expected_valid ||
               dut.stored_packet !== expected_buffer) begin
                errors=errors+1;
                case_failed=1;
                $display("ERROR: FFF changed storage: valid=%b buffer=%03h; expected valid=%b buffer=%03h",
                         stored_valid,dut.stored_packet,expected_valid,expected_buffer);
            end
        end
    end

    task automatic start_clean;
        guard=0;
        @(negedge clk); rst=1;enable=0;data_in=0;
        repeat(5) @(negedge clk);
        rst=0;enable=1;
        repeat(8) @(negedge clk);
        if(dut.state !== 2'd1 || stored_valid !== 0 || dut.stored_packet !== 0)
            $fatal(1,"Cannot initialize TXRX LISTEN with empty buffer");
    endtask

    task automatic send_third_input(input [11:0] packet);
        integer bit_index;
        // Only data_in[2] is driven. Idle levels on inputs #1/#2 remain zero.
        for(bit_index=11;bit_index>=0;bit_index=bit_index-1) begin
            @(negedge clk);data_in={packet[bit_index],2'b00};
        end
        @(negedge clk);data_in=0;
    endtask

    task automatic check_rejection(input bit has_previous);
        expected_valid=has_previous;
        expected_buffer=has_previous ? GOOD_PACKET : 12'h000;
        case_failed=0;guard=1;
        send_third_input(12'hFFF);
        // Covers receiver, RX FIFO, arbitration and local-storage update.
        repeat(100) @(negedge clk);
        guard=0;
        if(!case_failed)
            $display("PASS FFF rejected; previous_valid=%b buffer=%03h",has_previous,expected_buffer);
    endtask

    initial begin
        $dumpfile("tb_txrx_reject_ones.vcd");
        $dumpvars(0,tb_txrx_reject_ones);
        start_clean();
        check_rejection(0); // FFF must not turn an empty buffer valid.

        start_clean();
        send_third_input(GOOD_PACKET); // Positive control: same physical input.
        repeat(100) @(negedge clk);
        if(stored_valid !== 1 || dut.stored_packet !== GOOD_PACKET)
            $fatal(1,"Positive control failed: good packet not received on DATA_IN[2]");
        $display("PASS positive control: buffer=%03h",dut.stored_packet);
        check_rejection(1); // FFF must not overwrite a real stored packet.

        if(errors!=0) $fatal(1,"FFF REJECTION FAILED: %0d cases",errors);
        $display("ALL FFF REJECTION TESTS PASSED");
        $finish;
    end
    initial begin #200000; $fatal(1,"GLOBAL TIMEOUT"); end
endmodule
