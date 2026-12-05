# SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
# SPDX-License-Identifier: GPL-3.0-or-later
# Alternative build script for Linux users. The Taskfile (task --list) is the
# main way to build this practical, on Windows and Linux, and is what the
# workbook describes. This Makefile uses ghdl for VHDL simulation, gtkwave to
# view waveforms and vivado to synthesise and generate bit files for an FPGA.
# Original author: Dr. John A.R. Williams 2018
# Adapted & modified: Michael Pritchard 2019
# Further adapted Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk> 2025

# The conventions assumed by this makefile are given below in help definition
# below - just type `make help` to see them. 

# Add a separate line here for each top level unit that is to be synthesised
# defining all the sources that are to be included.
# The rules assume the top level entity name matches its vhdl filename
# and that the xdc constraints filename also matches
# It is important for simulations that the sources are in reverse heirarchical
# order i.e. later files have entities that depend on earlier ones.
# Note that you do not need to define the .xdc constraints file
# this script assumes that the constraints filename matches
# that of the top level of your design

all: msf_decode.cap top_level.cap rc_top_level.bit

# Note the dat or cap file in dependency list is the input data file for this test bench
# By default each test reads the output from the previous one
# If you wish to use the reference input data provided change the input filename in these dependency lists
# Don't forget to change back later

ip_filter.cap: rc_data.cap util.vhd ip_filter.vhd ip_filter_testbench.vhd 
rc_sync.cap: ip_filter.cap util.vhd rc_sync.vhd rc_sync_testbench.vhd
rc_sample.cap: rc_sync.cap util.vhd rc_sample.vhd rc_sample_testbench.vhd
rc_symbols.cap: rc_sample.cap util.vhd msf_symbols.vhd dcf_symbols.vhd rc_symbols_testbench.vhd
msf_decode.cap: rc_symbols.cap util.vhd msf_decode.vhd msf_decode_testbench.vhd
dcf_decode.cap: rc_symbols.cap util.vhd dcf_decode.vhd dcf_decode_testbench.vhd
# top level simulation runs all units
top_level.cap: trace_reader.dat util.vhd trace_reader.vhd ip_filter.vhd rc_sync.vhd rc_sample.vhd msf_symbols.vhd msf_decode.vhd reset_logic.vhd top_level_testbench.vhd
# top level synthesis
rc_top_level.bit rc_top_level.bin: util.vhd clk_prescaler.vhd display.vhd ip_filter.vhd rc_sync.vhd rc_sample.vhd msf_symbols.vhd msf_decode.vhd reset_logic.vhd rc_top_level.vhd

#Assert level which will terminate testbenches (currently ghdl only)
#change to "error" if you want to terminate at first error
ASSERT_LEVEL:=failure

#uncomment line below to use Vivado XSIM simulator instead of ghdl
#USE_XSIM:=TRUE

#################################################################
# You should not need to change anything below this line
#################################################################

# Conversion from original data to cap format
#rc_data.cap: trace_reader.dat util.vhd trace_reader.vhd rc_data_testbench.vhd 

export TMPDIR:=tmp
export LOGDIR:=log

# Find a Xilinx Vivado binary
dirs=/tools /opt /usr/local
VIVADO := $(foreach dir,$(dirs),$(shell ([ -d $(dir)/Xilinx/ ] && find $(dir)/Xilinx/ -path "*/bin/vivado" -executable)))
export USERID:=$(shell echo -n $$USER | md5sum | cut -c1-8)
export SEED:=$(shell printf "%d" 0x$(USERID) | cut -c1-5)

# FPGA partnumber for Basys 3 board
PARTNUMBER:=xc7a35tcpg236-1 
GHDLFLAGS:=--std=08 --workdir=$(TMPDIR)/
GHDLRUNFLAGS:=--ieee-asserts=disable-at-0 --stop-time=360sec --assert-level=$(ASSERT_LEVEL) -gSEED=$(SEED) 


define help
This makefile assumes the convention that testbenches are of the form
<[uut]_testbench.vhd> where [uut] is the name of the unit under test and
that vhdl entity names match the filenames in which they are defined.

The available commands are:
make <[uut].cap>             - run simulation to generate cap file (with dependences)
make <[uut].view>						 - plot the cap file trace
make <[uut]_testbench.view>  - view [uut] simulation waveforms
make <[uut].check>           - syntax check [uut]
make <[top].bit>             - generate bitstream for toplevel [top].vhdl
make <[top].program>         - programe board using [top].bit
make clean                   - delete all temporary generated files

Example:
make rc_sync.view
will go through all the steps to analyse, elabroate and simulate the
rc_sync_testbench and then run the traceplotter on the simulation output trace
endef
export help

help:
	@echo "$$help"

.PHONY: %.check
%.check:%.vhd
	@mkdir -p $(TMPDIR)
	ghdl -a $(GHDLFLAGS) $<

top_level_testbench: util.vhd trace_reader.vhd ip_filter.vhd rc_sync.vhd top_level_testbench.vhd
	for f in $?; do ghdl -a $(GHDLFLAGS) "$$f" ; done
	ghdl -r  $(GHDLFLAGS)  $@ $(GHDLRUNFLAGS) --wave=$@.ghw

.PHONY: %_testbench
%_testbench: util.vhd %.vhd %_testbench.vhd
ifndef USE_XSIM
	@mkdir -p $(TMPDIR)
	for f in $?; do ghdl -a $(GHDLFLAGS) "$$f" ; done
	ghdl -r  $(GHDLFLAGS)  $@ $(GHDLRUNFLAGS) --wave=$@.ghw
else
	$(dir $(VIVADO))xvhdl --nolog --2008 $(filter %.vhd,$^)
	$(dir $(VIVADO))xelab $*_testbench --debug all --nolog -generic_top "SEED=$(SEED)" --snapshot $*
	echo "$$XSIM_TCL" > xsim.tcl
	$(dir $(VIVADO))xsim  $* -t xsim.tcl -nolog
endif

%_testbench.ghw: %_testbench

export TEST_IN_FILENAME, TEST_OUT_FILENAME #Filenames passed as generics to testbenches

#TCL for xsim to display signals from UUT instantiation and run simulation to end
define XSIM_TCL
add_wave {{$*_testbench/uut}} 
run all
save_wave_config {$*_testbench.wcfg}
quit
endef
export XSIM_TCL

%.cap: TEST_OUT_FILENAME="$@"
%.cap: TEST_IN_FILENAME="$<"
%.cap:
ifndef USE_XSIM
	@mkdir -p $(TMPDIR)
	for f in $(filter %.vhd,$^); do ghdl -a $(GHDLFLAGS) "$$f" ; done
	ghdl -r  $(GHDLFLAGS)  $*_testbench $(GHDLRUNFLAGS) -gtest_in_filename=$(TEST_IN_FILENAME) -gtest_out_filename=$(TEST_OUT_FILENAME) --wave=$*_testbench.ghw
else
	$(dir $(VIVADO))xvhdl --nolog --2008 $(filter %.vhd,$^)
	$(dir $(VIVADO))xelab $*_testbench --debug all --nolog -generic_top "SEED=$(SEED)" -generic_top "test_in_filename=$(TEST_IN_FILENAME)" --generic_top "test_out_filename=$(TEST_OUT_FILENAME)" --snapshot $*
	echo "$$XSIM_TCL" > xsim.tcl
	$(dir $(VIVADO))xsim  $* -t xsim.tcl -nolog
endif

%_testbench.view:
ifndef USE_XSIM
	gtkwave $*_testbench.ghw --output=/dev/null&
else
	$(dir $(VIVADO))/xsim -g -view $*_testbench.wcfg $*.wdb
endif

.PHONY: %.view
%.view: %.cap
	./plottrace $*.cap &

.PHONY: clean
clean:
	@rm -fr $(TMPDIR) $(LOGDIR) tmp  *~ *.o *.bit *webtalk.* .Xil *.ghw  *.sav xsim.dir xsim_* xvhdl.* xelab.* xsim.* *.wdb *.wcfg
	@rm -f dcf_decode.cap  ip_filter.cap  msf_decode.cap rc_sample.cap  rc_symbols.cap  rc_sync.cap  top_level.cap  uptime_counter.cap

define SYNTHESIS_TCL
#step 1 read in source and constraint files
$(patsubst %.vhd,read_vhdl -vhdl2008 %.vhd;,$^)
read_xdc $*.xdc
#step 2 synthesise design
synth_design -top $* -part $(PARTNUMBER)
#step 3 run placement and logic optimisation
opt_design
power_opt_design
place_design
phys_opt_design
#step 4 run router, report actual utilisation and timing and drcs
route_design
report_utilization -file $(LOGDIR)/$*_utilisation.rpt
report_drc -file $(LOGDIR)/$*_drc.rpt
report_power -file $(LOGDIR)/$*_power.rpt
report_datasheet -file $(LOGDIR)/$*_datasheet.rpt
report_timing -file $(LOGDIR)/$*_timing.rpt
report_timing_summary -file $(LOGDIR)/$*_timing_summary.rpt
#step 5 output bitstream
set_property BITSTREAM.CONFIG.USERID $(USERID) [current_design]
write_bitstream -force $*.bit
endef
export SYNTHESIS_TCL

%.bit: 
	@mkdir -p $(TMPDIR) $(LOGDIR)
	echo $(VIVADO)
	@echo "$$SYNTHESIS_TCL" | $(VIVADO) -log $(LOGDIR)/$*_synth.log -nojournal -tempDir $(TMPDIR) -mode tcl
	@rm -fr *.jou *webtalk.* .Xil

define PROGRAM_TCL
open_hw_manager
connect_hw_server
open_hw_target
current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
set_property PROGRAM.FILE {$*.bit} [lindex [get_hw_devices] 0]
program_hw_devices [lindex [get_hw_devices] 0]
close_hw_target
disconnect_hw_server
close_hw_manager
quit
endef
export PROGRAM_TCL

.PHONY: %.program
%.program: %.bit
	@mkdir -p $(TMPDIR) $(LOGDIR)
	@echo "$$PROGRAM_TCL" | $(VIVADO) -log $(LOGDIR)/$*_prog.log -nojournal -tempDir $(TMPDIR) -mode tcl
	@rm -fr *.jou *webtalk.* .Xil

#tcl instructions to create bin file for flash
define BIN_TCL
$(patsubst %.vhd,read_vhdl -vhdl2008 %.vhd;,$^)
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property BITSTREAM.STARTUP.STARTUPCLK CCLK [current_design]
set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true
set_property config_mode SPIx4 [current_design]
synth_design -top $* -part $(PARTNUMBER)
read_xdc $*.xdc
place_design
route_design
set_property BITSTREAM.CONFIG.USERID $(USERID) [current_design]
write_bitstream -bin_file -force $*.bit
endef
export BIN_TCL

%.bin: 
	@mkdir -p $(TMPDIR) $(LOGDIR)
	@echo "$$BIN_TCL" | $(VIVADO) -log $(LOGDIR)/$*_synth.log -nojournal -tempDir $(TMPDIR) -mode tcl
	@rm -fr *.jou *webtalk.* .Xil

#tcl instructions to program flash  - derived from using GUI
define FLASH_TCL
open_hw_manager
connect_hw_server
open_hw_target
current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
create_hw_cfgmem -hw_device [lindex [get_hw_devices xc7a35t_0] 0] [lindex [get_cfgmem_parts {s25fl032p-spi-x1_x2_x4}] 0]
set_property PROGRAM.BLANK_CHECK  0 [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.ERASE  1 [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.CFG_PROGRAM  1 [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.VERIFY  1 [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.CHECKSUM  0 [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.ADDRESS_RANGE  {use_file} [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.FILES [list {$*.bin}] [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.PRM_FILE {} [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.ADDRESS_RANGE  {use_file} [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
set_property PROGRAM.UNUSED_PIN_TERMINATION {pull-none} [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
create_hw_bitstream -hw_device [lindex [get_hw_devices xc7a35t_0] 0] [get_property PROGRAM.HW_CFGMEM_BITFILE [ lindex [get_hw_devices xc7a35t_0] 0]]; program_hw_devices [lindex [get_hw_devices xc7a35t_0] 0]; refresh_hw_device [lindex [get_hw_devices xc7a35t_0] 0];
program_hw_cfgmem -hw_cfgmem [ get_property PROGRAM.HW_CFGMEM [lindex [get_hw_devices xc7a35t_0] 0]]
close_hw_target
disconnect_hw_server
close_hw_manager
quit
endef
export FLASH_TCL

.PHONY: %.flash
%.flash: %.bin
	@mkdir -p $(TMPDIR) $(LOGDIR)
	@echo "$$FLASH_TCL" | $(VIVADO) -log $(LOGDIR)/$*_prog.log -nojournal -tempDir $(TMPDIR) -mode tcl
	@rm -fr *.jou *webtalk.* .Xil

