# Build Instructions for Heart Monitor Project

This document provides detailed instructions for building and deploying the heart monitor system.

## Prerequisites

### Software Requirements

1. **FPGA Tools**:
   - Xilinx Vivado 2021.1 or later
   - Icarus Verilog (for simulation)
   - GTKWave (optional, for viewing waveforms)

2. **Cross-compilation Tools**:
   - `aarch64-linux-gnu-gcc` (ARM cross-compiler)
   - Install on Arch: `sudo pacman -S aarch64-linux-gnu-gcc`
   - Install on Ubuntu: `sudo apt install gcc-aarch64-linux-gnu`

3. **Python**:
   - Python 3.8 or later
   - `requests` library

### Hardware Requirements

- Genesys ZU5UV board
- MAX30102 heart rate sensor module
- USB cable for JTAG programming
- Network connection (for API communication)

## Build Process

### Step 1: Simulate with Icarus Verilog

Test the Verilog modules before synthesis:

```bash
cd scripts
./simulate.sh
```

Run specific testbenches:
```bash
./simulate.sh i2c        # I2C master only
./simulate.sh processor  # Heart rate processor only
./simulate.sh top        # Complete system
```

View waveforms:
```bash
gtkwave build/tb_heart_monitor.vcd
```

### Step 2: Create Vivado Project

#### Option A: Using TCL Script (Automated)

```bash
cd scripts
vivado -mode batch -source create_vivado_project.tcl
```

Then open the project:
```bash
vivado vivado_project/heart_monitor.xpr &
```

#### Option B: Manual Project Creation

1. Open Vivado
2. Create New Project
3. Select Genesys ZU5UV board (or part: xczu5ev-sfvc784-1-i)
4. Add all files from `rtl/` directory
5. Add constraints from `constraints/genesys_zu5uv.xdc`
6. Set `heart_monitor_top` as top module

### Step 3: Create Zynq Block Design

The heart monitor requires integration with the Zynq Processing System:

1. **Create Block Design**:
   - Tools → Create Block Design
   - Name: `design_1`

2. **Add Zynq UltraScale+ IP**:
   - Add IP: "Zynq UltraScale+ MPSoC"
   - Run Block Automation
   - Enable at least one PL-PS AXI interface

3. **Add Heart Monitor RTL**:
   - Create RTL Module from `heart_monitor_top`
   - Or add as packaged IP

4. **Connect Interfaces**:
   - Connect AXI4-Lite slave to Zynq PS AXI Master
   - Assign base address: `0xA0000000` (or your choice)
   - Connect `clk` to PS PL_CLK0 (100MHz)
   - Connect `rst_n` to PS PL_RESETN0

5. **Create HDL Wrapper**:
   - Right-click on block design → Create HDL Wrapper
   - Let Vivado manage wrapper

### Step 4: Synthesize and Implement

```tcl
# In Vivado TCL console
reset_run synth_1
launch_runs synth_1 -jobs 8
wait_on_run synth_1

launch_runs impl_1 -jobs 8
wait_on_run impl_1

launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1
```

Or use the GUI:
- Flow Navigator → Run Synthesis
- Flow Navigator → Run Implementation
- Flow Navigator → Generate Bitstream

### Step 5: Build Software

Build C driver and Python scripts:

```bash
cd scripts
./build_sw.sh
```

This will:
- Compile C driver using cross-compiler
- Check Python dependencies
- Make scripts executable

### Step 6: Program the FPGA

#### Export Hardware

1. File → Export → Export Hardware
2. Include bitstream
3. Save XSA file (e.g., `heart_monitor_wrapper.xsa`)

#### Program via JTAG

```bash
# Using Vivado Hardware Manager
# Or via command line:
vivado -mode tcl
connect_hw_server
open_hw_target
current_hw_device [get_hw_devices xczu5_0]
set_property PROGRAM.FILE {./heart_monitor.bit} [get_hw_devices xczu5_0]
program_hw_devices [get_hw_devices xczu5_0]
```

### Step 7: Boot Linux on Zynq

You'll need a Linux distribution for the Zynq ARM processors:
- PetaLinux (recommended)
- Ubuntu for ARM
- Custom Yocto build

Boot process:
1. Create boot image with FSBL, PMU firmware, U-Boot, and Linux
2. Program QSPI flash or use SD card
3. Boot the board

### Step 8: Deploy Software

Transfer files to the board:

```bash
# C driver test program
scp sw/c_driver/heart_monitor_test root@<board-ip>:/root/

# Python API client
scp sw/python_api/heart_api_client.py root@<board-ip>:/root/
scp sw/python_api/requirements.txt root@<board-ip>:/root/

# Install Python dependencies on board
ssh root@<board-ip>
pip3 install -r requirements.txt
```

### Step 9: Run on Board

#### Test C Driver

```bash
ssh root@<board-ip>
./heart_monitor_test
```

Expected output:
```
Heart Monitor Test Program
===========================

Waiting for sensor...
Sensor ready! Starting measurements...

[1698765432] HR:  72 BPM | SpO2:  98% | Status: Good
[1698765433] HR:  71 BPM | SpO2:  98% | Status: Good
...
```

#### Run API Client

```bash
# On the Zynq board
python3 heart_api_client.py --api-url http://your-server.com/api/heartrate

# Or with custom settings
python3 heart_api_client.py \
    --api-url http://192.168.1.100:8000/heartrate \
    --device-id PATIENT_001 \
    --interval 5
```

## Testing with Local API Server

For development, use the included test server:

```bash
# On your development machine or server
python3 sw/python_api/test_api_server.py
```

This starts a test server at `http://localhost:8000/test`

Then configure the client:
```bash
python3 heart_api_client.py --api-url http://<server-ip>:8000/test
```

## Troubleshooting

### Synthesis Errors

- Check Vivado version compatibility
- Verify all source files are added
- Check for syntax errors in RTL

### I2C Communication Issues

- Verify sensor connections (SDA, SCL, VCC, GND)
- Check pull-up resistors (typically 4.7kΩ)
- Verify sensor I2C address (0x57 for MAX30102)
- Check signal integrity with logic analyzer

### No Heart Rate Detected

- Ensure finger is properly placed on sensor
- Check LED brightness (adjust in `REG_LED1_PA`, `REG_LED2_PA`)
- Verify sensor is powered (3.3V)
- Monitor status register for error codes

### API Communication Failures

- Check network connectivity
- Verify API endpoint URL
- Check firewall settings
- Test with curl: `curl -X POST -H "Content-Type: application/json" -d '{"test":"data"}' http://your-api/endpoint`

### Memory Access Errors

- Verify base address matches Vivado address assignment
- Check that `/dev/mem` access is enabled
- Run with sudo/root privileges
- Verify memory-mapped region is not cached

## Additional Resources

- [Genesys ZU5UV Documentation](https://digilent.com/reference/programmable-logic/genesys-zu)
- [MAX30102 Datasheet](https://datasheets.maximintegrated.com/en/ds/MAX30102.pdf)
- [Zynq UltraScale+ TRM](https://www.xilinx.com/support/documentation/user_guides/ug1085-zynq-ultrascale-trm.pdf)
- [Vivado Design Suite User Guide](https://www.xilinx.com/support/documentation/sw_manuals/xilinx2021_1/ug893-vivado-ip.pdf)

