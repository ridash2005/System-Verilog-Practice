# RTL-Design

[![Language](https://img.shields.io/badge/Language-SystemVerilog-3377ff?style=for-the-badge&logo=cpu&logoColor=white)](https://en.wikipedia.org/wiki/SystemVerilog)
[![Simulator](https://img.shields.io/badge/Simulator-Icarus_Verilog-ff6600?style=for-the-badge&logo=vlc&logoColor=white)](http://iverilog.icarus.com/)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)
[![Maintenance](https://img.shields.io/badge/Maintained%3F-yes-00ff00?style=for-the-badge)](https://github.com/ridash2005/RTL-Design/graphs/commit-activity)

A collection of high-performance hardware modules and digital design patterns implemented in **SystemVerilog** and **Verilog**. This repository focuses on efficient RTL (Register Transfer Level) design, simulation, and verification of common hardware components.

---

## 🚀 Overview

This repository contains a suite of RTL designs ranging from basic arithmetic units to complex control logic and memory structures. Each module is accompanied by a dedicated testbench and design documentation to ensure reliability and clarity.

### Key Features
- **Synthesizable RTL**: Optimized for both FPGA and ASIC synthesis.
- **Verification Suites**: Robust testbenches using standard Verilog/SystemVerilog methodologies.
- **Comprehensive Documentation**: Detailed `DESIGN.md` for each module explaining the architecture and logic.

---

## 📂 Project Structure

The repository is organized into specific modules, each containing its own `rtl`, `tb`, and documentation:

| Module | Description | Implementation |
| :--- | :--- | :--- |
| **[BCLA Adder](./bcla_adder)** | Block Carry Lookahead Adder for high-speed addition. | SystemVerilog |
| **[BCLA Comparator](./bcla_comparator)** | Magnitude comparator based on BCLA logic. | SystemVerilog |
| **[Booth's Multiplier](./booths_multiplier)** | Signed binary multiplication using Booth's algorithm. | SystemVerilog |
| **[Shift-Add Multiplier](./shift_add_multiplier)** | Traditional sequential multiplier logic. | SystemVerilog |
| **[Sync FIFO](./sync_fifo)** | Synchronous First-In-First-Out memory buffer. | SystemVerilog |

---

## 🛠️ Tech Stack

- **Hardware Description Languages**: 
  - [SystemVerilog](https://www.accellera.org/community/systemverilog/)
  - [Verilog](https://en.wikipedia.org/wiki/Verilog)
- **Simulation & Verification**: 
  - [Icarus Verilog](http://iverilog.icarus.com/) - Open-source Verilog simulator.
  - [GTKWave](http://gtkwave.sourceforge.net/) - Fully featured waveform viewer.

---

## 🚦 Getting Started

### Prerequisites
Ensure you have the following tools installed:
- Icarus Verilog (`iverilog`)
- GTKWave

### Running Simulations
Navigate to any module directory and run the following commands:

```bash
# Compile the design and testbench
iverilog -o sim.vvp rtl/*.sv tb/*.sv

# Run simulation
vvp sim.vvp

# View waveforms
gtkwave dump.vcd
```

---

## 📜 License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for details.

---

## 👤 Author

**Rickarya Das**
- GitHub: [@ridash2005](https://github.com/ridash2005)
- LinkedIn: [Rickarya Das](https://www.linkedin.com/in/rickarya-das/)
