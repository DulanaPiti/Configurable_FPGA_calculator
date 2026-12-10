package require ::quartus::project
cd [file dirname [info script]]
project_new board_interactive -overwrite
set_global_assignment -name FAMILY "Cyclone IV E"
set_global_assignment -name DEVICE EP4CE22F17C6
set_global_assignment -name TOP_LEVEL_ENTITY board_interactive
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_board_interactive
foreach f {int_multiplier int_divider matrix_multiplier mul_tree} {
 set_global_assignment -name SYSTEMVERILOG_FILE ../../rtl/$f.sv
}
foreach f {board_interactive dsp_command} {
 set_global_assignment -name SYSTEMVERILOG_FILE ../rtl/$f.sv
}
source ../../quartus/board_pins.qsf
set_global_assignment -name SDC_FILE interactive.sdc
export_assignments
project_close
