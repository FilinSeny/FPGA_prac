module ram #(
    parameter int ADDR_WIDTH = 2,
    parameter CONFIG_FILE = "../data/config.mem",
    parameter ROUTE_FILE = ""
) (
    input  logic [ADDR_WIDTH-1:0] data_in,
    input  logic [ADDR_WIDTH-1:0] addr,
    input  logic                  we,
    input  logic                  clk,
    input  logic                  rst,

    output logic                  valid,
    output logic [ADDR_WIDTH-1:0] data_out,
    output logic [ADDR_WIDTH-1:0] loopback
);

    localparam int RAM_DEPTH = 2**ADDR_WIDTH;

    // Own router address
    logic [ADDR_WIDTH-1:0] config_mem [0:0];

    initial begin
        $readmemh(CONFIG_FILE, config_mem);
    end

    // Evaluate the one-word config ROM after time-zero $readmemh (Icarus).
    always_comb loopback = config_mem[0];

    // Routing table: logical addresses 0..RAM_DEPTH-1
    logic [ADDR_WIDTH-1:0] ram [0:RAM_DEPTH-1];

    // Optional firmware routing ROM. Empty path preserves legacy reset-to-zero.
    logic [ADDR_WIDTH-1:0] boot_routes [0:RAM_DEPTH-1];
    initial begin
        for (int i = 0; i < RAM_DEPTH; i++) begin
            boot_routes[i] = '0;
            ram[i] = '0;
        end
        if (ROUTE_FILE != "") begin
            $readmemh(ROUTE_FILE, boot_routes);
            $readmemh(ROUTE_FILE, ram);
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            for (int i = 0; i < RAM_DEPTH; i++) begin
                ram[i] <= boot_routes[i];
            end
        end else if (we && (addr != loopback)) begin
            ram[addr] <= data_in;
        end
    end

    assign valid = !we && !rst;

    assign data_out = (addr == loopback)
                    ? loopback
                    : ram[addr];

endmodule
