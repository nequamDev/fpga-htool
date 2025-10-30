## Project Plan: FPGA Heart Monitor on Genesys ZU5UV

### Goals
- **Acquire heart signal** (ECG preferred; PPG optional) on the Genesys ZU5UV.
- **Sample and pre-process** the signal in FPGA fabric (filtering, peak/QRS detection).
- **Stream results to an API server** from the PS (ARM) over Ethernet.
- **Use iVerilog** for module-level simulation/testbenches.

### Development Host (Arch Linux)
- Development host: Arch Linux. Target PS OS: PetaLinux/Digilent BSP.
- Install required tools on Arch:
  ```bash
  # Base dev tools
  sudo pacman -S --needed base-devel git make python python-pip curl jq

  # Simulation & wave viewer
  sudo pacman -S --needed iverilog gtkwave

  # Optional: pipx for CLI isolation
  sudo pacman -S --needed pipx && pipx ensurepath

  # HTTP client alternative (optional)
  sudo pacman -S --needed httpie

  # AUR helper if needed for unsupported packages
  sudo pacman -S --needed yay || sudo pacman -S --needed paru
  ```

### Architecture Overview
- **Sensor/ADC**: ECG front-end (e.g., AD8232/ADAS1000/ADS129x) or PPG module feeding an external ADC or SPI/I2C stream.
- **PL (FPGA fabric)**: Interfaces to ADC → buffering → digital filtering → feature extraction (peaks/QRS) → AXI-Stream to PS.
- **PS (ARM, Linux)**: Userspace daemon reads data (UIO/DMA/char device), batches and posts JSON to API server.
- **Networking**: Ethernet via Linux; HTTPS optional with TLS offload in software.
 - **File-based input (dev mode)**: Optional path to ingest samples from files (CSV/WAV/JSONL) when hardware sensor is unavailable.

### Data Path
1. Analog front-end → ADC (SPI/parallel) at 250–1000 Hz for ECG (typical 500 Hz, 12–16 bits).
2. PL captures samples, time-stamps, and optionally decimates.
3. PL runs band-pass filtering (e.g., 0.5–40 Hz) and peak/QRS detection (Pan–Tompkins-style or derivative threshold).
4. AXI-Stream into AXI DMA → PS memory.
5. PS daemon reads ring buffer, forms JSON payload, POSTs to API endpoint.

### File-Based Input Mode (no sensor required)
- Purpose: Develop and test end-to-end pipeline without ADC/sensor hardware.
- Supported formats (proposed):
  - CSV: one sample per line or timestamp,value; header optional.
  - WAV: mono PCM 16-bit; sample rate embedded; values scaled to ECG units.
  - JSONL: one JSON object per line `{timestamp, value}`.
- Playback options:
  - Real-time pacing using file’s sample rate or provided `--rate`.
  - Burst mode for faster-than-real-time testing.
  - Looping and segment range selection.
- Integration paths:
  - PS-only: `heartd --input-file ecg.csv` bypasses PL/AXI and feeds processing+API client.
  - Hybrid: PL receives synthetic AXI-Stream from PS for validating downstream blocks.
  - Simulation: testbenches read the same files for iVerilog golden vectors.

### Requirements and Specs (to confirm)
- **Signal**: ECG single lead (II) or PPG; target SNR > 20 dB.
- **Sample rate / resolution**: 500 Hz @ 16-bit (ECG), or 100–200 Hz (PPG).
- **Latency goal**: < 250 ms end-to-end.
- **API**: HTTPS POST `application/json` with auth token.
- **Power and safety**: Analog front-end isolation and patient safety requirements.

### Hardware Design Tasks (PL)
- Choose ADC interface: **SPI** (most common with ADS129x) or **parallel**.
- Implement modules:
  - `adc_spi_if`: SPI master for ADC readout (MISO-only or full-duplex).
  - `sample_fifo`: CDC-safe FIFO to AXI clock domain.
  - `bp_filter`: IIR/FIR band-pass in fixed-point.
  - `qrs_detect` or `peak_detect`: peak finding with refractory period.
  - `axi_stream_out`: stream samples/features to AXI DMA.
- Provide a top-level with clocking/reset and AXI4-Stream compliance.
- Create XDC constraints: clocks, SPI pins, interrupts to PS, timing.

### Simulation (iVerilog)
- Create self-checking testbenches with golden vectors:
  - Synthetic ECG/PPG waveforms + noise/baseline wander.
  - Verify filter magnitude/phase and fixed-point overflow margins.
  - Validate QRS/peak detection sensitivity/specificity across noise levels.
- Add pass/fail criteria and waveform dumps (VCD/GTKWave).
 - Add file-vector tests loading CSV/WAV/JSONL and comparing detected peaks to references.

### PS (ARM) Software
- Linux image via PetaLinux or Digilent BSP.
- Kernel drivers: use AXI DMA driver; expose a character device or UIO for userspace access.
- Userspace daemon (`heartd`):
  - mmap/read ring buffer of samples/features.
  - Batch into JSON with timestamps and device ID.
  - Retry/backoff, local buffering on network loss.
 - File playback utility (`heartd --input-file`): reads file, normalizes to 16-bit samples, applies same processing path, and posts to API with accurate timestamps.

### API Integration
- Endpoint (example): `POST /v1/telemetry/heart`
  - Headers: `Authorization: Bearer <token>`, `Content-Type: application/json`
  - Body example:
    ```json
    {
      "deviceId": "genesys-zu5uv-01",
      "timestamp": "2025-10-29T12:34:56Z",
      "sampleRateHz": 500,
      "samples": [123, 121, 118, ...],
      "features": {"hrBpm": 72, "rrIntervalsMs": [830, 835]}
    }
    ```
- Server response: 200 with ack ID. Use HTTPS and configurable URL.

### Bring-Up Checklist
- Verify clocks and resets on PL; SPI pinout and voltage levels.
- Loopback/synthetic mode: feed known waveform through PL and verify AXI path.
- Basic PS app: read N samples and print stats.
- Network check: DHCP/static IP; curl POST to API.
- End-to-end: live sensor → API → dashboard/logs.
 - File-based run: `heartd --input-file <ecg.csv>` → API → validate payloads and timing.

### Milestones
1. Toolchains ready; repo scaffold and CI for iVerilog tests.
2. ADC IF + FIFO simulated and timing-clean.
3. Filters in fixed-point validated with vectors.
4. Peak/QRS detector meets accuracy on datasets.
5. AXI-Stream → DMA → PS userspace path operational.
6. API client posts reliably with retries and metrics.
7. Field test with real sensor, capture logs.

### Risks and Mitigations
- Analog noise/baseline wander: robust filtering; hardware shielding.
- Fixed-point overflow: headroom analysis and saturation safeguards.
- Timing closure: pipeline filters; constrain SPI; CDC with formal checks.
- Network dropouts: local queue and retry with exponential backoff.
- Security: HTTPS, token rotation, minimal PII.
 - Vivado on Arch Linux: official support is limited. Options:
   1) Install via AUR (unsupported) using an AUR helper (e.g., `yay -S vivado`),
   2) Use Docker/Podman container with X11 for the GUI when needed,
   3) Use a remote/cloud machine with licensed Vivado and run project TCL in batch.
   Minimal remote batch flow from Arch host:
   ```bash
   # Trigger remote build
   ssh user@friend-vivado "vivado -mode batch -source scripts/vivado_create_project.tcl"
   # Sync artifacts
   rsync -avz build/ user@friend-vivado:/path/to/artifacts/
   ```

### Work Packages (Actionable)
- Vivado/Vitis setup for Genesys ZU5UV project and board files.
- HDL: `adc_spi_if`, `sample_fifo`, `bp_filter`, `qrs_detect`, `axi_stream_out`.
- iVerilog: unit tests and system-level testbench with synthetic ECG.
- PS/Linux: minimal userspace DMA reader and JSON POST client.
- API: define schema, endpoint URL, auth token management.
- Ops: scripts for deployment, logging, and on-device config.
 - PS tool: file playback mode supporting CSV/WAV/JSONL with real-time pacing.
 - PL build workflow: when on Arch host, execute Vivado builds on a remote machine via SSH with batch TCL.

### Next Steps
1. Confirm sensor/ADC choice and sample specs.
2. Initialize repo structure (hdl/, tb/, ps/, docs/) and CI for iVerilog.
3. Implement `adc_spi_if` + loopback test to API client using synthetic data.
4. Implement `heartd --input-file` to enable development without hardware.


