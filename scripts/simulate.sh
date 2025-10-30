#!/bin/bash
# Simulation script using Icarus Verilog

set -e  # Exit on error

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo "========================================"
echo "  Heart Monitor - Icarus Verilog Simulation"
echo "========================================"
echo ""

# Check if iverilog is installed
if ! command -v iverilog &> /dev/null; then
    echo -e "${RED}Error: iverilog not found!${NC}"
    echo "Install with: sudo pacman -S iverilog"
    exit 1
fi

# Directories
RTL_DIR="../rtl"
SIM_DIR="../sim"
BUILD_DIR="./build"

# Create build directory
mkdir -p $BUILD_DIR

# Function to run a simulation
run_simulation() {
    local testbench=$1
    local module_name=$(basename $testbench .v)
    
    echo -e "${YELLOW}Running: $module_name${NC}"
    echo "----------------------------------------"
    
    # Compile
    echo "Compiling..."
    iverilog -g2012 \
        -o $BUILD_DIR/$module_name.vvp \
        -I $RTL_DIR \
        -s $module_name \
        $RTL_DIR/*.v \
        $testbench
    
    if [ $? -ne 0 ]; then
        echo -e "${RED}✗ Compilation failed!${NC}"
        return 1
    fi
    
    # Run simulation
    echo "Simulating..."
    cd $BUILD_DIR
    vvp $module_name.vvp
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Simulation completed${NC}"
        
        # Check if VCD file was generated
        if [ -f "$module_name.vcd" ]; then
            echo "  VCD file: build/$module_name.vcd"
            echo "  View with: gtkwave build/$module_name.vcd"
        fi
    else
        echo -e "${RED}✗ Simulation failed!${NC}"
        return 1
    fi
    
    cd ..
    echo ""
}

# Parse command line arguments
if [ $# -eq 0 ]; then
    # Run all testbenches
    echo "Running all testbenches..."
    echo ""
    
    for tb in $SIM_DIR/tb_*.v; do
        run_simulation $tb
    done
else
    # Run specific testbench
    case $1 in
        i2c)
            run_simulation $SIM_DIR/tb_i2c_master.v
            ;;
        processor|hr)
            run_simulation $SIM_DIR/tb_hr_processor.v
            ;;
        top|system)
            run_simulation $SIM_DIR/tb_heart_monitor.v
            ;;
        *)
            echo "Unknown testbench: $1"
            echo ""
            echo "Usage: $0 [testbench]"
            echo ""
            echo "Available testbenches:"
            echo "  i2c        - I2C master controller"
            echo "  processor  - Heart rate processor"
            echo "  top        - Complete system"
            echo ""
            echo "Or run without arguments to simulate all"
            exit 1
            ;;
    esac
fi

echo "========================================"
echo -e "${GREEN}All simulations complete!${NC}"
echo "========================================"
echo ""
echo "To view waveforms:"
echo "  gtkwave build/<testbench>.vcd"
echo ""

