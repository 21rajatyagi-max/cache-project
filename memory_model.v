// memory_model.v
// Simple synchronous memory that responds to req in 2 cycles for realism

module memory_model #(
    parameter ADDR_WIDTH = 16,
    parameter DATA_WIDTH = 32,
    parameter MEM_WORDS = 1 << 12
)(
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   req,
    input  wire                   we,
    input  wire [ADDR_WIDTH-1:0]  addr,
    input  wire [DATA_WIDTH-1:0]  wdata,
    output reg                    ready,
    output reg [DATA_WIDTH-1:0]   rdata
);

reg [DATA_WIDTH-1:0] mem [0:MEM_WORDS-1];
reg [1:0] lat;
reg [ADDR_WIDTH-1:0] lat_addr;
reg lat_we;
reg [DATA_WIDTH-1:0] lat_wdata;

integer k;
initial begin
    for (k=0; k<MEM_WORDS; k=k+1) mem[k] = 32'h0 + k;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ready <= 0;
        rdata <= 0;
        lat <= 0;
        lat_addr <= 0;
        lat_we <= 0;
    end else begin
        if (req) begin
            lat <= 2; // two cycles latency
            lat_addr <= addr;
            lat_we <= we;
            lat_wdata <= wdata;
            ready <= 0;
        end else if (lat != 0) begin
            lat <= lat - 1;
            if (lat == 1) begin
                if (lat_we) begin
                    mem[lat_addr] <= lat_wdata;
                end
                rdata <= mem[lat_addr];
                ready <= 1;
            end else begin
                ready <= 0;
            end
        end else begin
            ready <= 0;
        end
    end
end

endmodule
