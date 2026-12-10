create_clock -name clk -period 20.000 [get_ports {clk}]
derive_clock_uncertainty
set_false_path -from [get_ports {reset_n}]
set_false_path -to [get_ports {passed failed running heartbeat}]
# JTAG mailbox is an asynchronous, host-held bundled-data transfer.
# Cut ONLY the input of the first synchronization stage. The meta->sync
# path and all later logic remain timed at 50 MHz.
set_false_path -to [get_registers {*controller|source_meta[*]}]
# Probe data is stable before ack and until the next transaction. Review
# the vendor-generated JTAG timing and unconstrained-path reports after fit.
