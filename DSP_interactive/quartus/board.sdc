create_clock -name clk -period 20.000 [get_ports {clk}]
derive_clock_uncertainty

# External asynchronous button feeds the reset synchronizer.
set_false_path -from [get_ports {reset_n}]

# LEDs are indicators without external synchronous timing requirements.
set_false_path -to [get_ports {passed failed running heartbeat}]
