# Quick Start Guide - FPGA Heart Monitor

Get your heart monitor up and running in minutes!

## 🚀 Fast Track (For Experienced Users)

```bash
# 1. Simulate the design
cd scripts
./simulate.sh

# 2. Build software
./build_sw.sh

# 3. Create Vivado project
vivado -mode batch -source create_vivado_project.tcl

# 4. In Vivado: Create block design, synthesize, implement, generate bitstream

# 5. Deploy to board
scp ../sw/python_api/heart_api_client.py root@<board-ip>:/root/
scp ../sw/c_driver/heart_monitor_test root@<board-ip>:/root/

# 6. Run on board
ssh root@<board-ip>
python3 heart_api_client.py --api-url http://your-api.com/heartrate
```

## 📋 Prerequisites Checklist

- [ ] Genesys ZU5UV board
- [ ] MAX30102 sensor module
- [ ] Vivado 2021.1+ installed
- [ ] Icarus Verilog installed (`sudo pacman -S iverilog`)
- [ ] ARM cross-compiler (`sudo pacman -S aarch64-linux-gnu-gcc`)
- [ ] Python 3.8+
- [ ] Linux running on Zynq board

## 🔌 Hardware Connections

### MAX30102 Sensor to Pmod JA

| Sensor Pin | Pmod JA Pin | Function |
|------------|-------------|----------|
| VCC        | Pin 12      | 3.3V Power |
| GND        | Pin 5       | Ground |
| SDA        | Pin 1       | I2C Data |
| SCL        | Pin 2       | I2C Clock |
| INT        | Pin 3       | Interrupt (optional) |

**Important**: Ensure 4.7kΩ pull-up resistors on SDA and SCL (usually included on sensor module).

## 🧪 Testing Phase 1: Simulation

Verify the design works before programming hardware:

```bash
cd scripts
./simulate.sh
```

View waveforms (requires GTKWave):
```bash
gtkwave build/tb_heart_monitor.vcd
```

Expected output:
```
✓ Compilation completed
✓ Simulation completed
  VCD file: build/tb_heart_monitor.vcd
```

## 🛠️ Build Phase 2: FPGA Bitstream

### Automated (TCL Script)

```bash
cd scripts
vivado -mode batch -source create_vivado_project.tcl
vivado vivado_project/heart_monitor.xpr &
```

### Manual Steps

1. **Open Vivado** → Create New Project
2. **Select Board**: Genesys ZU5UV (xczu5ev-sfvc784-1-i)
3. **Add Sources**:
   - RTL: All files in `rtl/` directory
   - Constraints: `constraints/genesys_zu5uv.xdc`
   - Simulation: All files in `sim/` directory
4. **Create Block Design**:
   - Add Zynq UltraScale+ MPSoC IP
   - Run Block Automation
   - Add heart_monitor_top as RTL module
   - Connect AXI interface (base address: 0xA0000000)
   - Connect clocks and resets
5. **Generate Bitstream**:
   - Run Synthesis → Run Implementation → Generate Bitstream

## 💻 Build Phase 3: Software

```bash
cd scripts
./build_sw.sh
```

This builds:
- C driver library and test program
- Python API client

## 📦 Deployment

### Transfer Files to Board

```bash
# Set your board IP
BOARD_IP=192.168.1.100

# Transfer C test program
scp sw/c_driver/heart_monitor_test root@$BOARD_IP:/root/

# Transfer Python API client
scp sw/python_api/heart_api_client.py root@$BOARD_IP:/root/
scp sw/python_api/requirements.txt root@$BOARD_IP:/root/
```

### On the Board

```bash
ssh root@$BOARD_IP

# Install Python dependencies
pip3 install -r requirements.txt

# Make executable
chmod +x heart_monitor_test heart_api_client.py
```

## 🏃 Running the System

### Option 1: C Test Program (Local Testing)

```bash
ssh root@<board-ip>
sudo ./heart_monitor_test
```

Expected output:
```
Heart Monitor Test Program
===========================

Waiting for sensor...
Sensor ready! Starting measurements...

[1698765432] HR:  72 BPM | SpO2:  98% | Status: Good
[1698765433] HR:  73 BPM | SpO2:  97% | Status: Good
```

### Option 2: Python API Client (Production)

#### Start Test API Server (Development)

On your development machine:
```bash
python3 sw/python_api/test_api_server.py
```

#### Run Client on Board

```bash
ssh root@<board-ip>

# Basic usage
sudo python3 heart_api_client.py --api-url http://192.168.1.10:8000/test

# With custom settings
sudo python3 heart_api_client.py \
    --api-url http://your-api.com/api/heartrate \
    --device-id PATIENT_001 \
    --interval 5 \
    --sample-rate 100
```

Expected output:
```
Heart monitor driver initialized at 0xA0000000
Heart monitor enabled
Starting heart monitor client (interval: 5.0s)
API endpoint: http://192.168.1.10:8000/test
Device ID: PATIENT_001

Waiting for sensor to be ready...
Sensor ready! Starting data transmission...

✓ Data sent: HR=72 BPM, SpO2=98%, Status=normal
✓ Data sent: HR=73 BPM, SpO2=97%, Status=normal
```

## 🐛 Troubleshooting

### "Permission denied" when accessing /dev/mem

```bash
# Run with sudo
sudo ./heart_monitor_test
sudo python3 heart_api_client.py --api-url ...
```

### "Sensor not ready after timeout"

1. Check sensor connections (VCC, GND, SDA, SCL)
2. Verify sensor has power (LED should blink)
3. Check I2C pull-up resistors
4. Test I2C with: `i2cdetect -y 0` (address should be 0x57)

### "No heart rate detected"

1. Place finger firmly on sensor (don't press too hard)
2. Wait 5-10 seconds for calculation
3. Check status: Should show "Calculating" → "Good"
4. Try adjusting LED current in `hr_sensor_ctrl.v` (REG_LED1_PA, REG_LED2_PA)

### "API connection error"

1. Test network: `ping your-api-server.com`
2. Test API endpoint: `curl -X POST http://your-api/endpoint`
3. Check firewall settings
4. Verify URL is correct

### Compilation errors in Vivado

1. Update Vivado to 2021.1 or later
2. Check all RTL files are added to project
3. Verify board part is correct
4. Check constraint file pin assignments

## 📊 Expected Performance

- **Heart Rate Range**: 30-200 BPM
- **Accuracy**: ±2 BPM (typical)
- **Update Rate**: 1-2 seconds
- **SpO2 Range**: 70-100%
- **SpO2 Accuracy**: ±2% (typical)
- **I2C Speed**: 400 kHz
- **Sample Rate**: 100 samples/second (configurable)

## 🔍 Verification Checklist

- [ ] Simulation passes all testbenches
- [ ] Bitstream generates without errors
- [ ] Board boots and runs Linux
- [ ] `/dev/mem` accessible
- [ ] Sensor detected on I2C bus
- [ ] LEDs indicate sensor ready
- [ ] Heart rate detected within 10 seconds
- [ ] API receives data successfully

## 📚 Next Steps

Once basic system is working:

1. **Calibration**: Adjust LED currents and thresholds for your sensor
2. **API Integration**: Connect to real backend server
3. **Database**: Store historical data
4. **Alerts**: Implement abnormal HR/SpO2 detection
5. **Dashboard**: Create web dashboard for visualization
6. **Multi-sensor**: Expand to multiple patient monitoring

## 🆘 Getting Help

If you encounter issues:

1. Check `scripts/README_BUILD.md` for detailed instructions
2. Review testbench simulations for hardware issues
3. Check Vivado logs: `vivado_project/heart_monitor.runs/*/runme.log`
4. Verify pin constraints match your hardware connections
5. Use logic analyzer to debug I2C communication

## 📄 Project Structure

```
heart/
├── README.md              # Overview and architecture
├── QUICKSTART.md          # This file
├── rtl/                   # Verilog source files
├── sim/                   # Testbenches
├── sw/                    # Software (C/Python)
├── scripts/               # Build and simulation scripts
└── constraints/           # FPGA pin constraints
```

## 🎉 Success!

If you see heart rate data flowing to your API server, congratulations! You've successfully built an FPGA-based biomedical monitoring system.

Happy monitoring! 💓

