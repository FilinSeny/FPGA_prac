`timescale 1ns/1ps

// One FPGA image per SELF_ADDR. The runner supplies a real ../data/config.mem
// for each address 1..3. No force, no RAM preload, no serial loopback wire.
// Only KEY/SW/RESET drive the DUT; hierarchical signals are observation-only.
module tb_self_packets #(
    parameter integer SELF_ADDR = 3
);
    localparam [1:0] SELF = 2'(SELF_ADDR);
    localparam integer DEBOUNCE = 2; // Accelerated button debounce for simulation.
    reg clk=0;
    always #10 clk=~clk; // 50 MHz
    reg reset_n=0;
    reg [1:0] keys=2'b11, switches=2'b11;
    wire [2:0] tx;
    top #(.CLK_MHZ(50), .DEBOUNCE_CYCLES(DEBOUNCE)) dut (
        .CLK(clk), .RESET(reset_n), .KEY(keys), .SW(switches),
        .DATA_IN(3'b000), .DATA_OUT(tx), .LED(), .SEG(), .DIG()
    );

    integer accepted_count=0, p;
    reg [11:0] expected_packet='0;
    reg [11:0] previous_packet='0;
    reg [11:0] observed_packet='0;
    reg took_local;

    // Scoreboard checks every cycle, not only the final third packet.
    always @(posedge clk) begin
        if (reset_n) begin
            if (dut.u_commutator.we_mem === 1'b1)
                $fatal(1,"SELF=%0d: unexpected routing-table write",SELF_ADDR);
            took_local = dut.u_commutator.packet_processor.accepted === 1'b1;
            if (took_local) begin
                if (!dut.u_commutator.packet_processor.is_local ||
                    !dut.u_commutator.packet_processor.manual_handshake)
                    $fatal(1,"SELF=%0d: expected internal self-delivery handshake",SELF_ADDR);
                if (dut.u_commutator.packet_processor.edited_packet !== expected_packet)
                    $fatal(1,"SELF=%0d: wrong accepted packet",SELF_ADDR);
                accepted_count=accepted_count+1;
            end
            #1; // Observe nonblocking writes to the storage register.
            if (tx !== 3'b000)
                $fatal(1,"SELF=%0d: self-addressed packet leaked to serial TX",SELF_ADDR);
            if (took_local) begin
                if (dut.u_commutator.packet_processor.stored_packet !== expected_packet ||
                    dut.u_commutator.has_stored_packet !== 1'b1)
                    $fatal(1,"SELF=%0d: buffer not overwritten at acceptance",SELF_ADDR);
                observed_packet=expected_packet;
            end else if (dut.u_commutator.packet_processor.stored_packet !== observed_packet)
                $fatal(1,"SELF=%0d: buffer changed without packet acceptance",SELF_ADDR);
        end
    end

    task automatic tick(input integer count);
        repeat(count) @(negedge clk);
    endtask

    task automatic press(input integer index);
        @(negedge clk); keys[index]=0;
        tick(8); keys[index]=1;
        tick(8);
    endtask

    task automatic set_switches(input [1:0] value);
        @(negedge clk); switches=~value; // Original top has active-low switches.
        tick(5);
    endtask

    task automatic check_empty_routes;
        integer address;
        for(address=0;address<4;address=address+1)
            if(dut.u_commutator.addr_tab.ram[address] !== 2'b00)
                $fatal(1,"SELF=%0d: RAM[%0d] changed",SELF_ADDR,address);
    endtask

    task automatic send_to_self(input [1:0] payload, input integer ordinal);
        integer cycle_count;
        expected_packet={3'b110,SELF,1'b0,SELF,payload,2'b10};
        previous_packet=observed_packet;
        press(0); // LISTEN -> MK_MSG; packet creator -> CONFIG_DST.
        if(dut.u_commutator.packet_processor.state !== 2'd2)
            $fatal(1,"SELF=%0d: cannot enter packet creation",SELF_ADDR);
        set_switches(SELF);
        press(0); // Confirm own destination.
        set_switches(payload);
        press(0); // Confirm payload; valid/ready completes local delivery.
        begin : wait_for_delivery
            for(cycle_count=0;cycle_count<100;cycle_count=cycle_count+1) begin
                @(negedge clk);
                if(accepted_count==ordinal &&
                   dut.u_commutator.packet_processor.state==2'd1) begin
                    if(dut.u_commutator.packet_processor.stored_packet !== expected_packet ||
                       dut.u_commutator.txrx_disp !== {4'ha,expected_packet})
                        $fatal(1,"SELF=%0d packet=%0d: buffer/display mismatch",SELF_ADDR,ordinal);
                    if(ordinal>1 && observed_packet===previous_packet)
                        $fatal(1,"SELF=%0d: previous packet remained in buffer",SELF_ADDR);
                    check_empty_routes();
                    $display("PASS SELF=%0d packet=%0d payload=%0d buffer=%012b previous=%012b",
                             SELF_ADDR,ordinal,payload,observed_packet,previous_packet);
                    disable wait_for_delivery;
                end
            end
            $fatal(1,"SELF=%0d packet=%0d: delivery timeout",SELF_ADDR,ordinal);
        end
        tick(20);
        if(accepted_count!=ordinal ||
           dut.u_commutator.packet_processor.stored_packet !== expected_packet)
            $fatal(1,"SELF=%0d: duplicate acceptance or unstable buffer",SELF_ADDR);
    endtask

    initial begin
        if(SELF_ADDR<1 || SELF_ADDR>3) $fatal(1,"SELF_ADDR must be 1..3");
        $dumpfile("tb_self_packets.vcd");
        $dumpvars(0,tb_self_packets);
        tick(6);
        reset_n=1;
        tick(8);
        if(dut.u_commutator.my_addr !== SELF)
            $fatal(1,"config.mem address=%b expected=%0d; use run_tests.py tb_self_packets",
                   dut.u_commutator.my_addr,SELF_ADDR);
        check_empty_routes();
        if(dut.u_commutator.has_stored_packet !== 0 ||
           dut.u_commutator.packet_processor.stored_packet !== 0)
            $fatal(1,"Buffer not empty after reset");
        press(1); // Outer IDLE -> TXRX_MODE, without RAM configuration.
        press(0); // Outer TXRX_MODE -> LISTEN.
        if(dut.u_commutator.state !== 5'd5 ||
           dut.u_commutator.packet_processor.state !== 2'd1)
            $fatal(1,"Cannot enter LISTEN");
        for(p=1;p<=3;p=p+1) send_to_self(2'(p),p);
        tick(40);
        if(accepted_count!=3) $fatal(1,"Expected exactly 3 stored packets");
        if(dut.u_commutator.my_addr !== SELF) $fatal(1,"Own address changed");
        check_empty_routes();
        $display("ALL SELF-PACKET TESTS PASSED: SELF=%0d, 3 packets, empty routing table",SELF_ADDR);
        $finish;
    end
    initial begin #200000; $fatal(1,"Self-packet test timeout"); end
endmodule
