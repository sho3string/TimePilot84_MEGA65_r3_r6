# Batch build of the Time Pilot '84 bitstream.
# Usage (from the CORE folder):  vivado -mode batch -source build_bitstream.tcl -tclargs R6
# The Shell firmware CORE/m2m-rom/m2m-rom.rom must already exist (make_rom.sh). The pre-synthesis
# hook that calls make_rom.sh is switched off here so that this also works on Windows.
set board [lindex $argv 0]
if {$board eq ""} { set board "R6" }
open_project CORE-${board}.xpr
set_property STEPS.SYNTH_DESIGN.TCL.PRE "" [get_runs synth_1]
reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
puts "SYNTH STATUS: [get_property STATUS [get_runs synth_1]]"
puts "IMPL STATUS:  [get_property STATUS [get_runs impl_1]]"
open_run impl_1
report_timing_summary -file timing_${board}.rpt
report_utilization -file utilization_${board}.rpt
puts "WNS: [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]"
