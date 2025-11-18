// cache.v
// 2-way set-associative cache (write-back, write-allocate) with LRU
`timescale 1ns/1ps
module cache #(
    parameter ADDR_WIDTH = 16,
    parameter DATA_WIDTH = 32,
    parameter NUM_SETS = 64  // must be power of two
)(
    input  wire                     clk,
    input  wire                     rst_n,
    // CPU interface
    input  wire                     cpu_req,     // 1 = request valid
    input  wire                     cpu_we,      // 1 = write, 0 = read
    input  wire [ADDR_WIDTH-1:0]    cpu_addr,
    input  wire [DATA_WIDTH-1:0]    cpu_wdata,
    output reg                      cpu_ready,   // 1 = response valid on read or write complete
    output reg  [DATA_WIDTH-1:0]    cpu_rdata,
    output reg                      cpu_hit,     // 1 = hit
    // Memory interface (simple synchronous memory handshake)
    output reg                      mem_req,
    output reg                      mem_we,
    output reg  [ADDR_WIDTH-1:0]    mem_addr,
    output reg  [DATA_WIDTH-1:0]    mem_wdata,
    input  wire                     mem_ready,
    input  wire [DATA_WIDTH-1:0]    mem_rdata
);

localparam ASSOC = 2;
localparam SET_IDX_BITS = $clog2(NUM_SETS);
localparam OFFSET_BITS = 0; // block size = 1 word
localparam TAG_BITS = ADDR_WIDTH - SET_IDX_BITS - OFFSET_BITS;
localparam WAY = ASSOC;

wire [SET_IDX_BITS-1:0] set_idx = cpu_addr[OFFSET_BITS +: SET_IDX_BITS];
wire [TAG_BITS-1:0] tag_in = cpu_addr[ADDR_WIDTH-1 -: TAG_BITS];

// Tag and data storage
reg [TAG_BITS-1:0] tag_mem [0:WAY-1][0:NUM_SETS-1];
reg               valid  [0:WAY-1][0:NUM_SETS-1];
reg               dirty  [0:WAY-1][0:NUM_SETS-1];
reg [DATA_WIDTH-1:0] data_mem [0:WAY-1][0:NUM_SETS-1];

// LRU: 0 -> way0 is LRU, 1 -> way1 is LRU
reg lru [0:NUM_SETS-1];

// internal state
reg [2:0] state;
localparam IDLE = 3'd0, CHECK = 3'd1, WRITEBACK = 3'd2, REFILL = 3'd3, RESPOND = 3'd4;

integer i, j;

// Behavioral implementation
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cpu_ready <= 0;
        cpu_rdata <= 0;
        cpu_hit <= 0;
        mem_req <= 0;
        mem_we <= 0;
        mem_addr <= 0;
        mem_wdata <= 0;
        state <= IDLE;
        for (i = 0; i < WAY; i = i + 1) begin
            for (j = 0; j < NUM_SETS; j = j + 1) begin
                valid[i][j] <= 0;
                dirty[i][j] <= 0;
                tag_mem[i][j] <= 0;
                data_mem[i][j] <= 0;
            end
        end
        for (j = 0; j < NUM_SETS; j = j + 1) lru[j] <= 0;
    end else begin
        // defaults
        cpu_ready <= 0;
        cpu_hit <= 0;
        mem_req <= 0;
        mem_we <= 0;
        mem_addr <= 0;
        mem_wdata <= 0;

        case (state)
            IDLE: begin
                if (cpu_req) begin
                    state <= CHECK;
                end
            end

            CHECK: begin
                // check both ways
                reg hit0, hit1;
                reg [DATA_WIDTH-1:0] d0, d1;
                hit0 = (valid[0][set_idx] && tag_mem[0][set_idx] == tag_in);
                hit1 = (valid[1][set_idx] && tag_mem[1][set_idx] == tag_in);
                d0 = data_mem[0][set_idx];
                d1 = data_mem[1][set_idx];

                if (hit0 || hit1) begin
                    cpu_hit <= 1;
                    cpu_ready <= 1;
                    if (hit0) begin
                        lru[set_idx] <= 1;
                        if (cpu_we) begin
                            data_mem[0][set_idx] <= cpu_wdata;
                            dirty[0][set_idx] <= 1;
                            cpu_rdata <= cpu_wdata;
                        end else begin
                            cpu_rdata <= d0;
                        end
                    end else begin
                        lru[set_idx] <= 0;
                        if (cpu_we) begin
                            data_mem[1][set_idx] <= cpu_wdata;
                            dirty[1][set_idx] <= 1;
                            cpu_rdata <= cpu_wdata;
                        end else begin
                            cpu_rdata <= d1;
                        end
                    end
                    state <= IDLE;
                end else begin
                    // miss: choose victim by LRU
                    reg sel_way;
                    sel_way = lru[set_idx]; // if lru==0 -> way0 LRU, else way1 LRU
                    // if victim dirty, writeback
                    if (dirty[sel_way][set_idx]) begin
                        // start writeback (one-cycle request)
                        mem_req <= 1;
                        mem_we <= 1;
                        mem_addr <= {tag_mem[sel_way][set_idx], set_idx};
                        mem_wdata <= data_mem[sel_way][set_idx];
                        state <= WRITEBACK;
                    end else begin
                        // directly request refill
                        mem_req <= 1;
                        mem_we <= 0;
                        mem_addr <= cpu_addr; // request line
                        state <= REFILL;
                    end
                end
            end

            WRITEBACK: begin
                mem_req <= 1;
                mem_we <= 1;
                if (mem_ready) begin
                    reg sel_way2;
                    sel_way2 = lru[set_idx];
                    dirty[sel_way2][set_idx] <= 0;
                    // request refill
                    mem_req <= 1;
                    mem_we <= 0;
                    mem_addr <= cpu_addr;
                    state <= REFILL;
                end
            end

            REFILL: begin
                mem_req <= 1;
                mem_we <= 0;
                mem_addr <= cpu_addr;
                if (mem_ready) begin
                    reg sel_way3;
                    sel_way3 = lru[set_idx];
                    tag_mem[sel_way3][set_idx] <= tag_in;
                    data_mem[sel_way3][set_idx] <= mem_rdata;
                    valid[sel_way3][set_idx] <= 1;
                    dirty[sel_way3][set_idx] <= 0;
                    // on read miss: return data, on write miss: write-allocate (overwrite and set dirty)
                    if (cpu_we) begin
                        data_mem[sel_way3][set_idx] <= cpu_wdata;
                        dirty[sel_way3][set_idx] <= 1;
                        cpu_rdata <= cpu_wdata;
                    end else begin
                        cpu_rdata <= mem_rdata;
                    end
                    cpu_ready <= 1;
                    cpu_hit <= 0;
                    // update LRU: this way is MRU, so set lru to opposite
                    lru[set_idx] <= ~sel_way3;
                    state <= IDLE;
                end
            end

            default: state <= IDLE;
        endcase
    end
end

endmodule
