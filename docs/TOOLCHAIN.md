## Toolchain Setup: Genesys ZU5UV Heart Monitor

### Vivado / Vitis (Xilinx)
- Install Vivado and Vitis (2022.2+ recommended). Ensure license for Zynq UltraScale+.
- Install Digilent board files for Genesys ZU variant (ZU5UV); verify exact part number.
- Verify `vivado` is on PATH.

#### Create project (batch)
```bash
cd /home/solo/Work/help/heart
vivado -mode batch -source scripts/vivado_create_project.tcl -tclargs vivado_project xczu5ev-ffvb1156-2-e
```

#### Next steps in Vivado
- Open the project GUI, set correct board/part if needed.
- Add IP: AXI DMA, Processor System (Zynq UltraScale+ MPSoC), clocking, and connect AXI-Stream from PL.
- Populate `constraints.xdc` with clocks, SPI, interrupts, and pin assignments.

### PetaLinux / Linux Image
- Install PetaLinux to generate a Linux image for PS.
- Enable AXI DMA driver and networking in kernel config.
- Generate BOOT.bin and rootfs, or use Digilent-provided image for Genesys ZU.

### iVerilog (already installed)
- Run unit tests:
```bash
cd /home/solo/Work/help/heart
make clean && make test
```
- View waves:
```bash
make waves
```

#### HDL modules and testbenches (simulation)
- `hdl/top_stub.v` + `tb/top_stub_tb.v`: smoke test of counter output
- `hdl/adc_stream.v` + `tb/adc_stream_tb.v`: simple 16-bit AXI-Stream source with backpressure test
- `hdl/axis_fifo.v` + `tb/axis_fifo_tb.v`: parameterized AXI-Stream FIFO with backpressure test

All testbenches are built and run by `make test`.

### No Vivado on this machine?
- You can proceed with PS-only development on Arch:
  - Use the file playback client to send real ECG data to your API.
  - Later, synthesize PL on a separate Ubuntu/Windows machine with Vivado and integrate.
- Run PS client (requires Python 3):
```bash
cd /home/solo/Work/help/heart
python3 ps/heartd.py --input-file samples/example.csv --format csv \
  --rate 500 --batch 250 --api-url https://api.example.com/v1/telemetry/heart \
  --device-id genesys-zu5uv-dev
# Optionally set token
export HEART_API_TOKEN=YOUR_TOKEN
```
- To run fast (no pacing): add `--burst`. To loop the file: `--loop`.

### Options to build PL without local Vivado
- Remote build VM (Ubuntu) with Vivado; pull repo and run TCL.
- GitHub/GitLab self-hosted runner with Vivado installed (license required).
- University/Company CI farm with licensed Vivado.

### Networking to API
- Ensure Ethernet is up (DHCP or static IP).
- Test connectivity:
```bash
curl -sS https://example.com/health
```

### Notes
- Confirm exact board part for Genesys ZU5UV to avoid synthesis issues.
- Use a separate Vivado version-managed environment to keep reproducibility.


