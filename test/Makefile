# Standalone RTL simulation. Use the shuttle template's gate-level Makefile
# for hardened netlists, standard-cell models, power ports and timing setup.
SIM ?= icarus
TOPLEVEL_LANG ?= verilog
COCOTB_TOPLEVEL = tb
COCOTB_TEST_MODULES = test
PROJECT_SOURCES = project.v control.v butterfly.v twiddle_rom.v
VERILOG_SOURCES = $(addprefix $(CURDIR)/../src/,$(PROJECT_SOURCES)) $(CURDIR)/tb.v
COCOTB_HDL_TIMEUNIT = 1ns
COCOTB_HDL_TIMEPRECISION = 1ps
ifeq ($(SIM),icarus)
COMPILE_ARGS += -g2012
ifeq ($(DUMP_WAVES),1)
COMPILE_ARGS += -DDUMP_WAVES
endif
endif
include $(shell cocotb-config --makefiles)/Makefile.sim

