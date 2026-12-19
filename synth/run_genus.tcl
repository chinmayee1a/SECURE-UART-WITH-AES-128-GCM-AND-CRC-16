# ====================================================================
# Genus synthesis script for the Secure UART
#
# Run from this directory:
#     genus -files synth/run_genus.tcl -log genus_run
#
# Before running, edit the three lines marked EDIT below.
# Reports and the netlist are written to genus_out/.
# ====================================================================

# --------------------------------------------------------------------
# EDIT 1: your library. Use the same "typical" .lib as the FINAL_6 run.
# --------------------------------------------------------------------
set LIB_DIR  /path/to/your/library/dir
set LIB_FILE typical.lib

# --------------------------------------------------------------------
# EDIT 2: which top to synthesize
#   secure_uart_top_syn : production settings (no fault injection,
#                         100 MHz / 115200 baud counters)    <- recommended
#   secure_uart_top     : same settings as the FINAL_6 run
#                         (fault injection on, CLK_FREQ=1000, BAUD=100),
#                         for a like-for-like comparison with the old reports
# --------------------------------------------------------------------
set TOP secure_uart_top_syn

# --------------------------------------------------------------------
# EDIT 3: optional switching activity for report_power.
#   Leave empty to use the tool's default toggle rates (what FINAL_6 used).
#   For a realistic number, dump a VCD of the DUT from xrun, e.g. add
#     -input dump.tcl   with:  database -open waves -vcd -default
#                              probe -create tb_top.dut -depth all -vcd
#                              run
#   then point VCD_FILE at it. Check 'help read_stimulus' in your Genus
#   version for the exact options.
#   The testbench simulates secure_uart_top, so its activity matches
#   TOP = secure_uart_top. With the production wrapper, use
#   -dut_instance /tb_top/dut and expect only an approximate mapping.
# --------------------------------------------------------------------
set VCD_FILE ""

# --------------------------------------------------------------------
set OUT genus_out
file mkdir $OUT

set_db init_lib_search_path $LIB_DIR
set_db library              $LIB_FILE
set_db init_hdl_search_path .

# Clock gating: most wide registers load once per packet, so gating them
# removes their clock and enable-mux power. Needs an ICG cell in the lib.
set_db lp_insert_clock_gating true

set rtl_list [open filelist_syn.f r]
set rtl_sources {}
foreach line [split [read $rtl_list] "\n"] {
    set source [string trim $line]
    if {$source ne "" && ![string match "#*" $source]} {lappend rtl_sources $source}
}
close $rtl_list
read_hdl -sv $rtl_sources
elaborate $TOP
check_design -unresolved

read_sdc synth/constraints.sdc

syn_generic
syn_map
syn_opt

# ---------------- reports ----------------
report_qor                            > $OUT/qor.rpt
report_timing -max_paths 20           > $OUT/timing.rpt
report_area                           > $OUT/area.rpt
report_gates                          > $OUT/gates.rpt
report_clock_gating                   > $OUT/clock_gating.rpt

if {$VCD_FILE ne ""} {
    read_stimulus -file $VCD_FILE -dut_instance /tb_top/dut
}
report_power                          > $OUT/power.rpt

write_hdl                             > $OUT/${TOP}_mapped.v
write_sdc                             > $OUT/${TOP}_mapped.sdc

puts "Done. Reports are in $OUT/"
