# zegar 100 MHz (LVDS)
set_property PACKAGE_PIN D7 [get_ports CLK_100MHz_P]
set_property PACKAGE_PIN D6 [get_ports CLK_100MHz_N]
set_property IOSTANDARD LVDS [get_ports CLK_100MHz_*]
create_clock -period 10.000 -name Clk_100MHz [get_ports CLK_100MHz_P]

# PS/2 A (plytka rozszerzen)
set_property PACKAGE_PIN AB10 [get_ports PS2A_Data]
set_property PACKAGE_PIN AB9  [get_ports PS2A_Clk]
set_property IOSTANDARD LVCMOS33 [get_ports PS2A_*]

# diody LED
set_property PACKAGE_PIN AF5 [get_ports {LED[0]}]
set_property PACKAGE_PIN AE7 [get_ports {LED[1]}]
set_property PACKAGE_PIN AH2 [get_ports {LED[2]}]
set_property PACKAGE_PIN AE5 [get_ports {LED[3]}]
set_property PACKAGE_PIN AH1 [get_ports {LED[4]}]
set_property PACKAGE_PIN AE4 [get_ports {LED[5]}]
set_property PACKAGE_PIN AG1 [get_ports {LED[6]}]
set_property PACKAGE_PIN AF2 [get_ports {LED[7]}]
set_property IOSTANDARD LVCMOS12 [get_ports {LED[*]}]

# OLED (I2C)
set_property PACKAGE_PIN AE12 [get_ports OLED_SCL]
set_property PACKAGE_PIN AF12 [get_ports OLED_SDA]
set_property IOSTANDARD LVCMOS33 [get_ports OLED_*]
