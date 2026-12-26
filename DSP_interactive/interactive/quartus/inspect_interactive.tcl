project_open board_interactive
create_timing_netlist -model slow -temperature 85 -voltage 1200
read_sdc
update_timing_netlist
report_timing -setup -from_clock [get_clocks clk] \
    -to_clock [get_clocks clk] -npaths 5 -detail full_path \
    -file interactive_setup.txt
report_timing -hold -from_clock [get_clocks clk] \
    -to_clock [get_clocks clk] -npaths 5 -detail full_path \
    -file interactive_hold.txt
delete_timing_netlist
project_close
