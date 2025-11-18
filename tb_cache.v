// tb_cache.v
`timescale 1ns/1ps
module tb_cache;

parameter ADDR_WIDTH = 16;
parameter DATA_WIDTH = 32;
parameter NUM_SETS = 64;

reg clk, rst_n;
reg cpu_req, cpu_we;
reg [ADDR_WIDTH-1:0] cpu_addr;
reg [DATA_WIDTH-1:0] cpu_wdata;
wire cpu_ready;
wire [DATA_WIDTH-1:0] cpu_rdata;
wire cpu_hit;

wire mem_req, mem_we;
wire [ADDR_WIDTH-1:0] mem_addr;
wire [DATA_WIDTH-1:0] mem_wdata;
wire mem_ready;
wire [DATA_WIDTH-1:0] mem_rdata;

cache #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH), .NUM_SETS(NUM_SETS)) uut (
    .clk(clk),
    .rst_n(rst_n),
    .cpu_req(cpu_req),
    .cpu_we(cpu_we),
    .cpu_addr(cpu_addr),
    .cpu_wdata(cpu_wdata),
    .cpu_ready(cpu_ready),
    .cpu_rdata(cpu_rdata),
    .cpu_hit(cpu_hit),
    .mem_req(mem_req),
    .mem_we(mem_we),
    .mem_addr(mem_addr),
    .mem_wdata(mem_wdata),
    .mem_ready(mem_ready),
    .mem_rdata(mem_rdata)
);

memory_model #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) mem (
    .clk(clk),
    .rst_n(rst_n),
    .req(mem_req),
    .we(mem_we),
    .addr(mem_addr),
    .wdata(mem_wdata),
    .ready(mem_ready),
    .rdata(mem_rdata)
);

initial begin
    $dumpfile("wave.vcd");
    $dumpvars(0, tb_cache);

    clk = 0;
    rst_n = 0;
    cpu_req = 0;
    cpu_we = 0;
    cpu_addr = 0;
    cpu_wdata = 0;

    #100;
    rst_n = 1;
    #20;

    tb_access(0, 1, 0); // read addr 1
    tb_access(0, 1, 0); // read addr 1 again
    integer setbits;
    integer setidx;
    setbits = $clog2(NUM_SETS);
    setidx = 1 & ((1<<setbits)-1);
    reg [15:0] addr_tag2;
    addr_tag2 = (2 << setbits) | setidx;
    tb_access(1, addr_tag2, 32'hDEADBEEF); // write
    tb_access(0, 1, 0);
    tb_access(0, 16'h00A0, 0);
    tb_access(1, 16'h00A0, 32'hCAFEBABE);

    #200;
    $finish;
end

task tb_access(input integer we, input [15:0] addr, input [31:0] wdata);
begin
    @(posedge clk);
    cpu_addr <= addr;
    cpu_wdata <= wdata;
    cpu_we <= we;
    cpu_req <= 1;
    @(posedge clk);
    cpu_req <= 0;
    wait (cpu_ready == 1);
    @(posedge clk);
    $display("TIME %0t : Access addr=0x%0h we=%0d hit=%0d rdata=0x%0h", $time, addr, we, cpu_hit, cpu_rdata);
    repeat (2) @(posedge clk);
end
endtask

always #5 clk = ~clk;

endmodule
