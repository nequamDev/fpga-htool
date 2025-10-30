# FPGA-Based Heart Monitor System
## Genesys ZU5UV Zynq UltraScale+ Board

This project implements a real-time heart monitor using the Genesys ZU5UV FPGA board with API connectivity for remote monitoring.

## System Architecture

### Hardware Components
- **FPGA Board**: Genesys ZU5UV (Zynq UltraScale+ ZU5EV)
- **Heart Rate Sensor**: MAX30102 (I2C-based pulse oximeter and heart rate sensor)
- **Communication**: I2C interface between sensor and FPGA

### System Overview
```
┌─────────────────────────────────────────────────────────┐
│                  Genesys ZU5UV Board                    │
│                                                         │
│  ┌──────────────┐        ┌─────────────────────────┐  │
│  │              │  AXI   │                         │  │
│  │   FPGA (PL)  │◄──────►│  ARM Processor (PS)     │  │
│  │              │        │  - Read sensor data     │  │
│  │  - I2C Master│        │  - HTTP client          │  │
│  │  - HR Processing      │  - API communication    │  │
│  └──────┬───────┘        └─────────────────────────┘  │
│         │                                              │
│         │ I2C                                          │
└─────────┼──────────────────────────────────────────────┘
          │
     ┌────▼────┐
     │MAX30102 │
     │ Sensor  │
     └─────────┘
```

## Project Structure

```
heart/
├── README.md
├── rtl/                    # Verilog/SystemVerilog RTL code
│   ├── i2c_master.v       # I2C master controller
│   ├── hr_sensor_ctrl.v   # MAX30102 sensor controller
│   ├── hr_processor.v     # Heart rate calculation logic
│   ├── axi_lite_slave.v   # AXI4-Lite interface
│   └── heart_monitor_top.v # Top-level integration
├── sim/                    # Simulation testbenches
│   ├── tb_i2c_master.v
│   ├── tb_hr_sensor_ctrl.v
│   └── tb_heart_monitor.v
├── sw/                     # Software for ARM processor
│   ├── c_driver/          # C driver
│   │   ├── heart_monitor.c
│   │   ├── heart_monitor.h
│   │   └── Makefile
│   └── python_api/        # Python API client
│       ├── heart_api_client.py
│       └── requirements.txt
├── constraints/            # FPGA constraints
│   └── genesys_zu5uv.xdc
└── scripts/               # Build and simulation scripts
    ├── simulate.sh
    └── build_sw.sh
```

## Hardware Setup

### MAX30102 Sensor Connections
- **VCC**: 3.3V
- **GND**: Ground
- **SDA**: I2C Data (Connect to FPGA I2C SDA pin)
- **SCL**: I2C Clock (Connect to FPGA I2C SCL pin)
- **INT**: Interrupt (Optional, can be connected to FPGA GPIO)

### Recommended Pin Mapping (Pmod JA on Genesys ZU5UV)
- Pin 1: SDA
- Pin 2: SCL
- Pin 3: INT (optional)
- Pin 4: GND
- Pin 5: VCC (3.3V)

## Quick Start

### 1. Simulation with Icarus Verilog
```bash
cd scripts
./simulate.sh
```

### 2. Build FPGA Bitstream
- Open Vivado 2021.1 or later
- Create new project targeting XCZU5EV-SFVC784-1-I
- Add all files from `rtl/` directory
- Add constraints from `constraints/`
- Synthesize, Implement, and Generate Bitstream

### 3. Build Software
```bash
cd sw/c_driver
make
```

### 4. Run API Client
```bash
cd sw/python_api
pip install -r requirements.txt
python heart_api_client.py --api-url http://your-api-server.com/api/heartrate
```

## Features

### FPGA (PL) Side
- I2C master controller with configurable clock speed (100kHz/400kHz)
- MAX30102 sensor initialization and data acquisition
- Real-time heart rate calculation from PPG signal
- AXI4-Lite slave interface for ARM processor communication
- DMA-ready FIFO for continuous data streaming

### Software (PS) Side
- Memory-mapped I/O for register access
- Efficient data reading via AXI interface
- RESTful API client (HTTP POST)
- JSON data formatting
- Configurable sampling rate and API endpoint

## Register Map (AXI Interface)

| Offset | Register Name      | Access | Description                          |
|--------|-------------------|--------|--------------------------------------|
| 0x00   | CTRL_REG          | R/W    | Control register (start/stop)        |
| 0x04   | STATUS_REG        | R      | Status (sensor ready, data valid)    |
| 0x08   | HR_DATA_REG       | R      | Heart rate value (BPM)              |
| 0x0C   | SPO2_DATA_REG     | R      | SpO2 percentage                     |
| 0x10   | FIFO_COUNT_REG    | R      | Number of samples in FIFO           |
| 0x14   | FIFO_DATA_REG     | R      | FIFO read data                      |
| 0x18   | CONFIG_REG        | R/W    | Configuration (sample rate, etc)    |

## API Data Format

The system sends heart rate data to the API server in JSON format:

```json
{
  "timestamp": "2025-10-29T12:34:56Z",
  "device_id": "ZU5UV_001",
  "heart_rate": 72,
  "spo2": 98,
  "status": "normal"
}
```

## Dependencies

### Hardware
- Genesys ZU5UV board
- MAX30102 sensor module
- USB cable for JTAG programming

### Software
- Vivado 2021.1+ (for synthesis)
- Icarus Verilog (for simulation)
- GCC ARM cross-compiler
- Python 3.8+
- Python packages: requests, json

## Development Workflow

1. **RTL Development**: Write and simulate Verilog modules using Icarus Verilog
2. **Integration**: Synthesize and implement design in Vivado
3. **Software Development**: Develop and test ARM software
4. **System Testing**: Test complete system with real sensor
5. **API Integration**: Configure and test API connectivity

## References

- [Genesys ZU5UV Reference Manual](https://digilent.com/reference/programmable-logic/genesys-zu/reference-manual)
- [MAX30102 Datasheet](https://datasheets.maximintegrated.com/en/ds/MAX30102.pdf)
- [Zynq UltraScale+ Technical Reference](https://www.xilinx.com/support/documentation/user_guides/ug1085-zynq-ultrascale-trm.pdf)

## License

MIT License - Feel free to use and modify for your projects!

## Author

Created for FPGA-based biomedical monitoring applications.

