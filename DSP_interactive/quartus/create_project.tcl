# Run from quartus/: quartus_sh -t create_project.tcl board_selftest
# Or core studies: int_multiplier / int_divider / matrix_multiplier.
package require ::quartus::project
set top [lindex $quartus(args) 0]
if {$top eq ""} {set top board_selftest}
if {$top ni {board_selftest int_multiplier int_divider matrix_multiplier}} {error "Unsupported top"}
project_new $top -overwrite
set_global_assignment -name FAMILY "Cyclone IV E"
set_global_assignment -name DEVICE EP4CE22F17C6
set_global_assignment -name TOP_LEVEL_ENTITY $top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_$top
foreach f [glob ../rtl/*.sv] {set_global_assignment -name SYSTEMVERILOG_FILE $f}
if {$top eq "board_selftest"} {
 if {![file exists board_pins.qsf] || ![file exists board.sdc]} {
  post_message -type warning "Board files missing. Create board_pins.qsf and board.sdc from verified board documentation before compiling/programming."
 } else {
  source board_pins.qsf
  set_global_assignment -name SDC_FILE board.sdc
 }
} else {
 # Core-only experiments: virtual pins avoid exhausting the FPGA package pins.
 # Clock remains a physical input for global-clock routing; this is NOT a board image.
 set ports {}
 if {$top eq "int_multiplier"} {
  set ports {rst start signed_mode {width_sel[*]} {a[*]} {b[*]} busy done error {product[*]}}
  set_parameter -name STEPS 1
 } elseif {$top eq "int_divider"} {
  set ports {rst start signed_mode {width_sel[*]} {a[*]} {b[*]} busy done error divide_by_zero overflow {quotient[*]} {remainder[*]}}
  set_parameter -name STEPS 1
 } else {
  set ports {rst start {size_sel[*]} wr_en wr_bank {wr_addr[*]} {rd_addr[*]} {wr_data[*]} {rd_data[*]} busy done error}
  set_parameter -name E 16
  set_parameter -name LANES 7
 }
 foreach p $ports {set_instance_assignment -name VIRTUAL_PIN ON -to $p}
 set_global_assignment -name SDC_FILE core.sdc
}
export_assignments
project_close
