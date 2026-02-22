
# Digital Logic Networks Project: Differential Digital Filter in VHDL

![Politecnico di Milano](img/LOGO.png)

This is the final project for the Digital Logic Design ("Reti Logiche") course (A.A. 2024-2025) at Politecnico di Milano. It features the VHDL implementation of a hardware module that processes numerical sequences using a differential filter with a configurable order (3 or 5).

---



## 1. System Architecture

The architecture follows a **structural design model**, with a clear separation between the **Control Unit (`Controller`)** and the **Data Processing Unit (`Datapath`)**. This approach enhances the code's maintainability and readability.

The data flow is managed by two **7-stage shift registers** and a **counter** that orchestrates memory addressing and the different processing phases.

### Top-Level Module (`project_reti_logiche`)

The main module interconnects the Controller and the Datapath, managing all external interface signals (memory, clock, reset).

![Top-Level RTL Schematic](img/PROJ.png)
*RTL schematic of the main module, showing the interconnection between the Controller and Datapath.*

---

### 1.1 Controller Module

The `Controller` is implemented as a **Finite State Machine (FSM)** that orchestrates all operations. It manages the communication protocol with the memory and enables the various parts of the Datapath according to the current state.

The main states are:
- **IDLE**: Awaits the `i_start` signal.
- **READ_SIZE**: Reads the 2 bytes specifying the sequence length (K).
- **READ_TYPE**: Reads the byte that defines the filter order (3 or 5).
- **READ_FILTER**: Reads the 7 filter coefficients from memory.
- **READ_DATA**: Sequentially reads the data to be filtered.
- **WRITE_DATA**: Writes the filtered result back to memory.
- **DONE**: Signals the completion of the process.

![Finite State Machine (FSM) Diagram](img/FSM_diagram.png)

### 1.2 Datapath Module

The `Datapath` is the computational core of the system. It performs all the mathematical operations required for filtering and is composed of three main blocks.

![Datapath RTL Schematic](img/DP.png)
*RTL schematic of the Datapath, highlighting its primary components.*

#### Key Datapath Components

1.  **Two Parallel `ShiftRegister`s (7-stage FIFOs)**:
    - One register stores the 7 filter coefficients.
    - The other manages a "sliding window" of 7 input data samples, implementing a FIFO (First-In-First-Out) policy.

2.  **`MulToAdd` (Multiply-and-Accumulate)**:
    - Performs 7 parallel multiplications between the filter coefficients and the corresponding data samples.
    - Sums all the products to compute the convolution result (a 16-bit value).
    - It operates in a purely combinational manner.

3.  **`Normalizer`**:
    - **Normalization**: Approximates the division by 12 or 60 using arithmetic shifts, with a correction for negative values to ensure proper rounding.
      - *Order 3*: `1/12 ≈ 1/16 + 1/64 + 1/256 + 1/1024`
      - *Order 5*: `1/60 ≈ 1/64 + 1/1024`
    - **Saturation**: Clamps the final result to the `[-128, 127]` range to comply with the 8-bit signed format.

---

## 2. Results and Simulation

### Synthesis Results

The design was synthesized using **Vivado 2016.4** targeting a **Xilinx Artix-7 (xc7a200tsbg484-1)** device. The resource utilization is extremely low, demonstrating the efficiency of the implementation.

| Site Type               | Used | Available | Util% |
| ----------------------- | ---- | --------- | ----- |
| Slice LUTs              | 837  | 134600    | 0.62% |
| Slice Registers         | 148  | 269200    | 0.05% |
| F7 Muxes                | 0    | 67300     | 0.00% |
| F8 Muxes                | 0    | 33650     | 0.00% |

### Simulation Waveforms

The module's functionality was verified through behavioral and post-synthesis simulations using a provided testbench. The waveforms below show the key phases of the operation.

| Initial Phase (Start) | Filter Coefficient Reading |
| :---: | :---: |
| ![Start Phase](simulation/waveforms/START.png) | ![Filter Reading](simulation/waveforms/FILTER.png) |
| **Data Reading & Result Writing** | **Processing Complete (Done)** |
| ![Data Reading and Writing](simulation/waveforms/DATA.png) | ![Done Phase](simulation/waveforms/DONE.png) |

#### Additional Tests

Numerous tests were conducted to cover critical and corner cases, including:
- **Reset handling between consecutive operations**.
- **Non-standard filter coefficients**.
- **Minimum sequence length (K=7)**.
- **Extreme input values (-128, +127)** to verify saturation logic.

Simulations of back-to-back scenarios (with and without a reset) confirm the design's robustness.

| Execution Without Reset | Execution With Reset |
| :---: | :---: |
| ![Without Reset](simulation/waveforms/BB1.png) | ![With Reset](simulation/waveforms/BB2.png) |

---

## 3. License

Copyright (c) 2024 [Your Name/Group Name]

Licensed under the MIT License. See the [LICENSE](LICENSE.txt) file for more information.