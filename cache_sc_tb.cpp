// cache_sc_tb.cpp
// SystemC testbench that instantiates the Verilated model (cache)
// Build with Verilator --sc --exe and link with SystemC

#include "Vcache.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include <systemc>
#include <iostream>
#include <cstdint>
#include <vector>

using namespace sc_core;
using namespace sc_dt;
using namespace std;

static const int ADDR_WIDTH = 16;
static const int DATA_WIDTH = 32;

struct SimpleMemory {
    std::vector<uint32_t> mem;
    SimpleMemory(size_t size_words=1<<12) {
        mem.resize(size_words);
        for (size_t i=0;i<size_words;i++) mem[i] = (uint32_t)i;
    }
    uint32_t read(uint32_t addr) {
        if (addr < mem.size()) return mem[addr];
        return 0;
    }
    void write(uint32_t addr, uint32_t data) {
        if (addr < mem.size()) mem[addr] = data;
    }
};

SC_MODULE(VerilatedCacheDriver) {
    Vcache *top;
    sc_in<bool> clk;
    sc_in<bool> rst_n;

    SimpleMemory mem;

    // CPU-side signals
    bool cpu_req, cpu_we;
    uint32_t cpu_addr, cpu_wdata;
    bool cpu_ready;
    uint32_t cpu_rdata;
    bool cpu_hit;

    // memory-side signals (cache -> memory)
    bool mem_req;
    bool mem_we;
    uint32_t mem_addr;
    uint32_t mem_wdata;
    bool mem_ready;
    uint32_t mem_rdata;

    // tracing
    VerilatedVcdC* tfp;

    SC_CTOR(VerilatedCacheDriver) {
        top = new Vcache;
        tfp = nullptr;
        SC_THREAD(run);
        sensitive << clk.pos();
        dont_initialize();
        cpu_req = cpu_we = false;
        cpu_addr = cpu_wdata = 0;
        mem_req = mem_we = false;
        mem_addr = mem_wdata = 0;
        mem_ready = false;
        mem_rdata = 0;
    }

    void pulse_clock() {
        top->clk = 0;
        top->eval();
        top->clk = 1;
        top->eval();
        top->clk = 0;
        top->eval();
    }

    void update_inputs_to_verilated() {
        top->cpu_req = cpu_req;
        top->cpu_we  = cpu_we;
        top->cpu_addr = cpu_addr;
        top->cpu_wdata = cpu_wdata;
        // capture mem signals from cache
        mem_req = top->mem_req;
        mem_we  = top->mem_we;
        mem_addr = top->mem_addr;
        mem_wdata = top->mem_wdata;
    }

    void read_outputs_from_verilated() {
        cpu_ready = top->cpu_ready;
        cpu_rdata = top->cpu_rdata;
        cpu_hit   = top->cpu_hit;
        top->mem_ready = mem_ready;
        top->mem_rdata = mem_rdata;
    }

    void run() {
        // reset sequence
        top->rst_n = 0;
        top->clk = 0;
        top->eval();
        wait(SC_ZERO_TIME);
        for (int i=0;i<2;i++) {
            pulse_clock();
            wait(SC_ZERO_TIME);
        }
        top->rst_n = 1;
        top->eval();

        // enable tracing
        Verilated::traceEverOn(true);
        top->trace(tfp = new VerilatedVcdC, 99);
        tfp->open("wave.vcd");

        SimpleMemory sysmem(1<<12);

        auto cpu_access = [&](bool we, uint32_t addr, uint32_t wdata) {
            cpu_addr = addr;
            cpu_wdata = wdata;
            cpu_we = we;
            cpu_req = true;
            pulse_clock();
            cpu_req = false;

            // wait for cpu_ready
            for (int i=0;i<500;i++) {
                update_inputs_to_verilated();
                top->eval();
                if (mem_req) {
                    // simple zero-cycle response: provide rdata and set mem_ready for this cycle
                    mem_rdata = sysmem.read(mem_addr);
                    if (mem_we) sysmem.write(mem_addr, mem_wdata);
                    mem_ready = true;
                } else {
                    mem_ready = false;
                }
                read_outputs_from_verilated();
                if (cpu_ready) {
                    cout << sc_time_stamp() << " : Access addr=0x" << hex << addr << dec
                         << " we=" << we << " hit=" << cpu_hit << " rdata=0x" << hex << cpu_rdata << dec << endl;
                    break;
                }
                pulse_clock();
                wait(SC_ZERO_TIME);
            }
            pulse_clock();
        };

        // Test sequence
        cpu_access(false, 1, 0);
        cpu_access(false, 1, 0);
        cpu_access(true, 0x0201, 0xDEADBEEF);
        cpu_access(false, 1, 0);
        cpu_access(false, 0x00A0, 0);
        cpu_access(true, 0x00A0, 0xCAFEBABE);

        // finish
        tfp->flush();
        tfp->close();
        cout << "Test finished." << endl;
        sc_stop();
    }

    ~VerilatedCacheDriver() {
        delete top;
    }
};

int sc_main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    sc_clock clk("clk", sc_time(10, SC_NS));
    sc_signal<bool> rstn("rstn");

    VerilatedCacheDriver driver("driver");
    driver.clk(clk);
    driver.rst_n(rstn);

    sc_start();
    return 0;
}
