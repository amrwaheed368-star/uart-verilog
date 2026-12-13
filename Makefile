# uart-verilog - build and simulate with Icarus Verilog
IVERILOG ?= iverilog
VVP      ?= vvp
TOP      ?= tb_uart
RTL      := $(wildcard rtl/*.v)
TB       := tb/tb_uart.v
BUILD    := build
SIMV     := $(BUILD)/$(TOP)

.PHONY: all sim wave lint clean

all: sim

$(BUILD):
	mkdir -p $(BUILD)

$(SIMV): $(RTL) $(TB) | $(BUILD)
	$(IVERILOG) -g2012 -Wall -o $@ $(RTL) $(TB)

sim: $(SIMV)
	$(VVP) $(SIMV)

wave: sim
	@echo "waveform written to tb_uart.vcd (open with: gtkwave tb_uart.vcd)"

lint: | $(BUILD)
	$(IVERILOG) -g2012 -Wall -o /dev/null $(RTL)

clean:
	rm -rf $(BUILD) tb_uart.vcd
