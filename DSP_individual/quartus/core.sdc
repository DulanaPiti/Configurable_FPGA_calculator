# Exploratory 50 MHz constraint ONLY; not a claim that timing is met.
create_clock -name clk -period 20.000 [get_ports clk]
derive_clock_uncertainty
# Virtual core I/O has no board timing contract. Report register-to-register paths.
set_false_path -from [get_ports {rst start signed_mode width_sel* a* b* size_sel* wr_en wr_bank wr_addr* rd_addr* wr_data*}]
set_false_path -to [get_ports {busy done error divide_by_zero overflow product* quotient* remainder* rd_data*}]
