# Genesys ZU5UV Constraint File for Heart Monitor
# Xilinx Zynq UltraScale+ ZU5EV

###############################################################################
# Clock Constraints
###############################################################################

# System clock - 100MHz (you may need to adjust based on your design)
# For Zynq designs, the PL clock usually comes from PS via FCLK
# This is typically defined in the block design, not in XDC

###############################################################################
# I2C Interface to MAX30102 Sensor
###############################################################################
# Using Pmod JA connector (adjust pins based on your actual connections)

# I2C SDA - Pmod JA Pin 1
set_property PACKAGE_PIN G9 [get_ports sensor_sda]
set_property IOSTANDARD LVCMOS33 [get_ports sensor_sda]
set_property PULLUP true [get_ports sensor_sda]
set_property SLEW FAST [get_ports sensor_sda]

# I2C SCL - Pmod JA Pin 2
set_property PACKAGE_PIN E8 [get_ports sensor_scl]
set_property IOSTANDARD LVCMOS33 [get_ports sensor_scl]
set_property PULLUP true [get_ports sensor_scl]
set_property SLEW FAST [get_ports sensor_scl]

###############################################################################
# Status LEDs
###############################################################################
# Using on-board LEDs (adjust LD numbers based on preference)

# LED Ready - LD0
set_property PACKAGE_PIN D5 [get_ports led_ready]
set_property IOSTANDARD LVCMOS33 [get_ports led_ready]

# LED Heartbeat - LD1
set_property PACKAGE_PIN D6 [get_ports led_heartbeat]
set_property IOSTANDARD LVCMOS33 [get_ports led_heartbeat]

# LED Error - LD2
set_property PACKAGE_PIN A5 [get_ports led_error]
set_property IOSTANDARD LVCMOS33 [get_ports led_error]

###############################################################################
# I2C Timing Constraints
###############################################################################

# I2C runs at 400kHz, so period is 2.5us
# Create a virtual clock for I2C
create_clock -period 2500.000 -name i2c_clk_virtual

# Set false paths for I2C signals (async to system clock)
set_false_path -from [get_ports sensor_sda]
set_false_path -to [get_ports sensor_sda]
set_false_path -from [get_ports sensor_scl]
set_false_path -to [get_ports sensor_scl]

###############################################################################
# Additional Constraints
###############################################################################

# Set max delay for LED outputs (not critical timing)
set_max_delay -to [get_ports led_*] 20.000

###############################################################################
# Configuration Settings
###############################################################################

# Configuration mode
set_property CONFIG_MODE SPIx4 [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]

# Configuration bank voltage
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

###############################################################################
# Notes
###############################################################################
# 1. Pin assignments for Pmod JA are examples - verify against your schematic
# 2. For Zynq designs, most clocking is handled in the block design
# 3. AXI signals don't need pin constraints (internal to PS-PL interface)
# 4. Adjust LED pins based on Genesys ZU5UV board layout
# 5. If using different Pmod connectors, update PACKAGE_PIN assignments
#
# Genesys ZU5UV Pin Reference:
# - Consult the Genesys ZU5UV schematic for exact pin assignments
# - Pmod connectors: JA, JB, JC, JD available
# - LEDs: LD0-LD7 available on board
#
# Example Pmod JA pinout (verify with board docs):
# Pin 1 (JA1): G9
# Pin 2 (JA2): E8
# Pin 3 (JA3): E9
# Pin 4 (JA4): E6
# Pin 7 (JA7): D9  (GND)
# Pin 12 (JA12): (VCC)

