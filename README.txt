# On-chip 2-way Set-Associative Cache (Verilog) + SystemC testbench

Files in this package:
- cache.v           : Verilog cache module (2-way, LRU, write-back)
- cache_sc_tb.cpp   : SystemC driver using the Verilated cache (produces wave.vcd)
- memory_model.v    : Simple memory model used by Verilog testbench
- tb_cache.v        : Verilog testbench (Icarus Verilog friendly, produces wave.vcd)
- Makefile          : convenience targets for Verilator and Icarus simulation
- README.txt        : this file

## Quick start (Icarus Verilog, no SystemC)
If you want to run a simple Verilog-only simulation (no SystemC / Verilator needed):

```bash
make iverilog
# this generates wave.vcd and run output in console
gtkwave wave.vcd   # to view waveform
```

## Quick start (Verilator + SystemC)
If you have Verilator and SystemC installed (Ubuntu example using pkg-config):

```bash
make verilator
./obj_dir/Vcache   # run the SystemC-driven Verilated model
gtkwave wave.vcd   # open produced waveform
```

Notes:
- The Verilator build uses `pkg-config --cflags --libs systemc` to find SystemC includes and libs. If your system has SystemC installed elsewhere, update the Makefile accordingly.
- The SystemC testbench writes `wave.vcd` using Verilator tracing. The Verilog TB (`tb_cache.v`) also produces `wave.vcd` when run with Icarus.

## What to expect
The test sequences perform reads and writes and will print access lines showing address, hit/miss, and returned data.

## If you need help
Tell me which environment you're using (Windows+WSL, Linux, Codespaces, Replit) and I will give exact commands for that environment.
