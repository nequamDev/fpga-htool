# Simple iVerilog scaffold for running testbenches in tb/

IVERILOG=iverilog
VVP=vvp
WAVEVIEWER=gtkwave

HDL_DIR=hdl
TB_DIR=tb
BUILD_DIR=build

TB_SOURCES=$(wildcard $(TB_DIR)/*_tb.v)

.PHONY: all clean test waves

all: test

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

test: $(BUILD_DIR)
	@set -e; \
	for tb in $(TB_SOURCES); do \
	  name=$$(basename $$tb .v); \
	  echo "[iVerilog] Compiling $$name"; \
	  $(IVERILOG) -g2012 -I $(HDL_DIR) -o $(BUILD_DIR)/$$name.vvp $$tb $(HDL_DIR)/*.v; \
	  echo "[iVerilog] Running $$name"; \
	  $(VVP) $(BUILD_DIR)/$$name.vvp; \
	done

waves:
	$(WAVEVIEWER) $(BUILD_DIR)/*.vcd &

clean:
	rm -rf $(BUILD_DIR)

.PHONY: heartd
heartd:
	python3 ps/heartd.py --help


