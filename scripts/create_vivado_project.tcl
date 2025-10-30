# Vivado TCL Script for Heart Monitor Project
# Creates a Vivado project for Genesys ZU5UV board

# Project settings
set project_name "heart_monitor"
set project_dir "./vivado_project"
set part_name "xczu5ev-sfvc784-1-i"
set board_part "digilentinc.com:genesys-zu-5ev:part0:1.1"

# Create project
create_project $project_name $project_dir -part $part_name -force

# Set board part if available
if {[string length $board_part] > 0} {
    set_property board_part $board_part [current_project]
}

# Set project properties
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
set_property default_lib work [current_project]

puts "INFO: Creating project for Genesys ZU5UV..."

# Add RTL source files
puts "INFO: Adding RTL sources..."
add_files -fileset sources_1 [glob ../rtl/*.v]

# Add simulation files
puts "INFO: Adding simulation sources..."
add_files -fileset sim_1 [glob ../sim/tb_*.v]

# Add constraint files
puts "INFO: Adding constraints..."
add_files -fileset constrs_1 ../constraints/genesys_zu5uv.xdc

# Set top module
set_property top heart_monitor_top [current_fileset]
set_property top tb_heart_monitor [get_filesets sim_1]

# Update compile order
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "INFO: Project created successfully!"
puts ""
puts "Next steps in Vivado:"
puts "1. Create a Block Design for the Zynq UltraScale+ PS"
puts "2. Add the heart_monitor_top as a custom IP or RTL module"
puts "3. Connect the AXI interface to the Zynq PS"
puts "4. Assign the base address for AXI registers (e.g., 0xA0000000)"
puts "5. Create HDL wrapper and synthesize"
puts "6. Implement design and generate bitstream"
puts ""
puts "For automation, you can create a block design with:"
puts "  source create_block_design.tcl"
puts ""

# Optional: Create a simple block design (commented out - requires more setup)
# source create_block_design.tcl

puts "Project location: [get_property directory [current_project]]"

