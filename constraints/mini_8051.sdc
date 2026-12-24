create_clock -name clk_50m -period 20.000 [get_ports {clk_50m}]
derive_clock_uncertainty

set_false_path -from [get_ports {cpu_reset_n pb[*] sw[*]}]
set_false_path -to   [get_ports {led[*] seg[*] dig[*] seg_extra lcd_data[*] lcd_rs lcd_rw lcd_e lcd_guard}]
