## Project Progress: FPGA Heart Monitor on Genesys ZU5UV

### How to use this file
- Append a new dated entry under "Logs" for each meaningful change.
- Update the checklist as milestones are reached.
- Keep "Next actions" aligned with current focus for quick handoff.

### Current status (high-level)
- Planning complete; file-based input mode defined for development without sensor.
- Project scaffold created; toolchain scripts/docs added; iVerilog smoke test ready.
 - Dev host: Arch Linux; PS target: PetaLinux/Digilent BSP.

### Milestones checklist
- [x] Define requirements and signal source (ECG/PPG) and sampling specs
- [x] Set up Vivado/Vitis toolchains for Genesys ZU5UV and project scaffolding
- [ ] Design HDL for ADC interface and sample capture (AXI-Stream to PS)
- [ ] Implement signal processing (filtering + QRS/peaks) in FPGA fabric
- [ ] Create comprehensive iVerilog testbenches and golden-vector tests
- [ ] Integrate PS (ARM) software to read AXI data and buffer
- [ ] Implement network client to send data to API server (HTTP/HTTPS)
- [ ] Board bring-up: pin constraints, clocks, DDR, MIO, boot
- [ ] End-to-end demo: capture, process, and POST to API, measure latency
- [ ] Docs: API schema, deployment guide, maintenance
 - [x] Add PS file playback mode to feed samples from CSV/WAV/JSONL

### Logs
- 2025-10-29
  - Created initial `PLAN.md` with goals, architecture, data path, PL/PS tasks, simulation, API, bring-up, milestones, risks, work packages, and next steps.
  - Updated plan with "File-Based Input Mode" to support CSV/WAV/JSONL playback, real-time pacing, burst, and looping.
  - Created project TODOs to track milestones and added item for file playback.
  - Created project scaffold: `hdl/`, `tb/`, `scripts/`, `docs/` and `Makefile`.
  - Added Vivado batch script `scripts/vivado_create_project.tcl` for Genesys ZU project creation and placeholder constraints.
  - Added iVerilog smoke test: `hdl/top_stub.v` and `tb/top_stub_tb.v`; `make test` compiles and runs locally with VCD output.
  - Wrote `docs/TOOLCHAIN.md` with exact commands to generate the Vivado project and run iVerilog tests.
  - Constraint identified: Vivado not available on Arch; pivoted to PS-only workflow for now.
  - Implemented PS client `ps/heartd.py` with CSV/JSONL file playback, pacing/burst, looping, and HTTP POST to API; added `ps/requirements.txt`.
  - Updated docs with "No Vivado" section, including commands to run PS client and options for remote PL builds.
  - Added `hdl/adc_stream.v` (simple AXI-Stream 16-bit source) and `tb/adc_stream_tb.v` testbench with backpressure; `make test` passing.
  - Added `hdl/axis_fifo.v` (AXI-Stream FIFO) and `tb/axis_fifo_tb.v` with backpressure; integrated into `make test`.

### Risks / issues
- Sensor/ADC not yet available; using file-based input mode for development.
- Toolchain setup pending; potential lead time for board support configuration.
 - Vivado on Arch: use remote/cloud build (friend-hosted) or container/AUR; batch via TCL.

### Next actions
- Set up Vivado/Vitis toolchains for Genesys ZU5UV and scaffold the project.
- Implement any remaining PS client features (WAV supported; extend with gain/scale, clipping checks).
- Expand HDL: add simple FIFO, optional downsampler, and AXI-lite control; create golden-vector tests.
 - Validate Arch host setup: install base dev tools, iverilog, gtkwave via pacman.
 - Configure remote Vivado access: SSH to friend’s host and run TCL batch build.

### References
- See `PLAN.md` for detailed architecture and tasks.

