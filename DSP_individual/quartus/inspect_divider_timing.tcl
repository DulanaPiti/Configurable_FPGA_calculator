project_open int_divider
create_timing_netlist -model slow -temperature 85 -voltage 1200
read_sdc
update_timing_netlist
report_timing -setup -npaths 1 -detail full_path \
    -file divider_critical_path.txt
delete_timing_netlist
project_close
