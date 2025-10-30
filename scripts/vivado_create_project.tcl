# Vivado project creation script for Genesys ZU board family

# Usage (non-interactive):
#   vivado -mode batch -source scripts/vivado_create_project.tcl -tclargs <project_dir> <part_or_board>

set proj_dir   [lindex $argv 0]
set part_or_bd [lindex $argv 1]

if { $proj_dir eq "" } {
  set proj_dir "vivado_project"
}

if { $part_or_bd eq "" } {
  # Placeholder: common ZU-5EV part used by some Genesys ZU variants
  # Confirm exact part/board file for your specific Genesys ZU5UV
  set part_or_bd "xczu5ev-ffvb1156-2-e"
}

file mkdir $proj_dir
create_project heart_monitor $proj_dir -part $part_or_bd -force

# Add sources
add_files -norecurse [glob ../hdl/*.v]
update_compile_order -fileset sources_1

# Create empty constraints file to be populated
set xdc_file [file join $proj_dir "constraints.xdc"]
if {![file exists $xdc_file]} {
  set fp [open $xdc_file "w"]
  puts $fp "# Clock and pin constraints for Genesys ZU5UV go here"
  close $fp
  add_files -fileset constrs_1 $xdc_file
}

# Top module placeholder
set_property top top_stub [current_fileset]

# Create block design (optional, can be extended later)
create_bd_design "system"

save_bd_design

puts "Vivado project created at $proj_dir with part/board: $part_or_bd"


