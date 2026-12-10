# NTT tests: RTL by default, GF180MCU gate netlist when GATES=yes.
SIM ?= icarus
TOPLEVEL_LANG ?= verilog
COCOTB_TOPLEVEL = tb
COCOTB_TEST_MODULES = test
COCOTB_HDL_TIMEUNIT = 1ns
COCOTB_HDL_TIMEPRECISION = 1ps

SRC_DIR = $(CURDIR)/../src
PROJECT_SOURCES = project.v control.v butterfly.v twiddle_rom.v

ifneq ($(GATES),yes)
SIM_BUILD = sim_build/rtl
VERILOG_SOURCES = $(addprefix $(SRC_DIR)/,$(PROJECT_SOURCES))
else
SIM_BUILD = sim_build/gl
COMPILE_ARGS += -DGL_TEST -DFUNCTIONAL -DUSE_POWER_PINS -DSIM
COMPILE_ARGS += -DUNIT_DELAY=\#1

# PDK_ROOT is supplied by Tiny Tapeout's GL action. Locally, set it to
# the directory containing gf180mcuD, or override GF180_VERILOG_DIR.
GF180_VERILOG_DIR ?= $(PDK_ROOT)/gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/verilog
VERILOG_SOURCES = $(GF180_VERILOG_DIR)/primitives.v
VERILOG_SOURCES += $(GF180_VERILOG_DIR)/gf180mcu_fd_sc_mcu7t5v0.v
# The GDS action copies the hardened, power-connected netlist here.
VERILOG_SOURCES += $(CURDIR)/gate_level_netlist.v
endif

COMPILE_ARGS += -I$(SRC_DIR)
ifeq ($(SIM),icarus)
COMPILE_ARGS += -g2012
endif
VERILOG_SOURCES += $(CURDIR)/tb.v

# No -fst option: tb.v writes real VCD to the workflow's expected tb.vcd.
COCOTB_MAKEFILES ?= $(shell cocotb-config --makefiles)
include $(COCOTB_MAKEFILES)/Makefile.sim