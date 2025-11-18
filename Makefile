.PHONY: all verilator iverilog clean
all: verilator

# Verilator build (SystemC)
verilator:
	verilator --cc --sc --exe cache.v cache_sc_tb.cpp -CFLAGS "`pkg-config --cflags --libs systemc`" --build -j --trace || true
	@echo "Run: ./obj_dir/Vcache"

# Icarus Verilog simulation (no SystemC)
iverilog:
	iverilog -o sim.vvp cache.v memory_model.v tb_cache.v
	vvp sim.vvp

clean:
	rm -rf obj_dir sim.vvp wave.vcd *.o *.vcd
