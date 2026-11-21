---
document_type: asic_ip_design_specification
document_id: "CONV3X3-SOC-SPEC"
title: "CONV3X3 SoC Design Specification"
ip_name: "CONV3X3 SoC (Implementation C)"
version: "1.0"
status: "Implemented and verified in simulation"
language: "Verilog-2005 (IEEE 1364-2005)"
rtl_rules: "Project rules of riscv_soc_conv3x3 (CLAUDE.md) and the coding style of the reused Implementation A platform"
csr_spec: "None: the register map is defined in section 11 (DEC-001)"
---

# CONV3X3 SoC Design Specification

> **Purpose:** Normative design contract of Implementation C of EE3215 Milestone 1: the single-cycle RV32I SoC of Implementation A extended with a memory-mapped 3x3 convolution accelerator that is a loop-controlled FSMD with exactly one hardware multiplier.
>
> Requirement terms: **shall** = mandatory and testable; **should** = recommended; **may** = optional. Every mandatory requirement has a REQ ID, a verification method and a row in section 19.

## Document map

1. [Purpose, scope, and product context](#1-purpose-scope-and-product-context)
2. [Normative references and precedence](#2-normative-references-and-precedence)
3. [Requirements and traceability](#3-requirements-and-traceability)
4. [Features and configurations](#4-features-and-configurations)
5. [Architecture](#5-architecture)
6. [External interfaces and ports](#6-external-interfaces-and-ports)
7. [Clock, reset, and power](#7-clock-reset-and-power)
8. [Parameters and elaboration configurations](#8-parameters-and-elaboration-configurations)
9. [Data representation and arithmetic](#9-data-representation-and-arithmetic)
10. [Detailed functional behavior](#10-detailed-functional-behavior)
11. [Register and programming model](#11-register-and-programming-model)
12. [Error handling and recovery](#12-error-handling-and-recovery)
13. [Performance, power, and area](#13-performance-power-and-area)
14. [RTL implementation contract](#14-rtl-implementation-contract)
15. [Verification specification](#15-verification-specification)
16. [DFT and testability](#16-dft-and-testability)
17. [Physical design and timing integration](#17-physical-design-and-timing-integration)
18. [Security, safety, and reliability](#18-security-safety-and-reliability)
19. [Requirement-to-verification traceability](#19-requirement-to-verification-traceability)
20. [Assumptions, dependencies, and decisions](#20-assumptions-dependencies-and-decisions)
21. [Glossary](#21-glossary)
22. [References used to shape this template](#22-references-used-to-shape-this-template)

## 1. Purpose, scope, and product context

### 1.1 Purpose and scope

Implementation C computes the valid 3x3 convolution (stride 1, no kernel flip) of an unsigned 8-bit image of W x H pixels (3 to 16 each) with a signed 8-bit kernel, giving a signed 32-bit output of (W-2) x (H-2) pixels. The CPU of Implementation A (single-cycle RV32I without a multiplier) keeps the data movement and control; the arithmetic moves into the CONV accelerator `conv_mmio`, mapped at `0x4000_0200`. The accelerator is the hardware form of the software loop nest of Implementation A: a controller with row, column and kernel-tap counters, incremental address generation, one 32-bit accumulator and exactly **one** hardware multiplier that computes one product per kernel tap. It is not a MAC array and not a pipelined multi-multiplier engine.

**Included:** the RTL of `conv_mmio`, `ctrl_status`, `conv_core`, `mul_core`; the adapted `soc_top` (CONV slot enabled); program C (`software/impl_c.S`); the self-checking testbenches `tb_soc_top` (system) and `tb_conv_mmio` (accelerator unit); the test data generator; the performance measurements required by the milestone.

**Excluded:** the CPU, IMEM, DMEM, MMIO decoder and GPIO RTL (reused unchanged from Implementation A, specified in its project); the MUL slot (Implementation B, tied off); `fpga_top` and the FPGA flow (open item OPEN-002); gate-level synthesis, timing closure and area (open item OPEN-003).

### 1.2 Deployment assumptions

| Item | Specification |
|---|---|
| Target SoC / product class | Teaching SoC of EE3215 (HCMUT): single-cycle RV32I CPU, 512 x 32 instruction ROM, 1024 x 32 data RAM, MMIO GPIO/LED, one accelerator slot |
| Technology / library assumptions | Simulation with QuestaSim 2021.2; FPGA prototype optional (outside this milestone); no ASIC library |
| Operating modes and workload | One convolution per START; image at most 16 x 16 (256 pixels), output at most 14 x 14 (196 values) |
| Security / privilege context | N/A: bare-metal single program, no privilege levels |
| External dependencies | CPU program C, MMIO decoder group 2 (`addr[11:8] = 2`), common clock and reset of `soc_top` |

### 1.3 Feature summary

| Feature ID | Feature | Required / optional | Configuration condition | Requirements |
|---|---|---|---|---|
| FEAT-001 | Loop-controlled 3x3 valid convolution with one multiplier | Required | `ENABLE_CONV = 1` | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-005 |
| FEAT-002 | MMIO register interface with local image, kernel and output memories and auto-increment pointers | Required | `ENABLE_CONV = 1` | REQ-REG-001 to REQ-REG-007 |
| FEAT-003 | START / BUSY / DONE control with defined behavior for invalid sizes and accesses while BUSY | Required | `ENABLE_CONV = 1` | REQ-REG-002, REQ-REG-003, REQ-FUNC-006, REQ-ERR-001 |
| FEAT-004 | Same software interface, data layout and test data as Implementation A for a direct A/C comparison | Required | Always | REQ-INT-001, REQ-INT-002, REQ-PERF-003 |

### 1.4 Real-world applications of the features

The course defines no product; the applications below are assumptions (ASM-001) that explain the chosen values.

| Feature ID | Real-world application (named system, example product) | What the application needs from the feature | Typical values | Consequence if missing or wrong | Requirements | Source |
|---|---|---|---|---|---|---|
| FEAT-001 | Edge-detection pre-processing (Laplacian / Sobel 3x3) on the tile buffer of a low-cost camera microcontroller, e.g. the motion trigger of a battery doorbell camera | Exact integer 3x3 sums of u8 pixels with s8 weights, computed by hardware so the CPU can sleep | 16 x 16 tile, 196 outputs, 9 products per output, |sum| at most 293760 | Wrong sums give false motion triggers; a software-only loop costs about 10x more cycles (section 13) and battery energy | REQ-FUNC-001, REQ-FUNC-003 | ASM-001 |
| FEAT-002 | Firmware driver of the same camera MCU that streams one tile into the accelerator with word stores | Simple word registers and auto-increment pointers, no DMA | 467 MMIO accesses per 16 x 16 tile | Without auto-increment every pixel would need an extra address write (about 2x more bus accesses) | REQ-REG-005, REQ-REG-007 | ASM-001 |
| FEAT-003 | Polling driver of the doorbell firmware | A sticky DONE flag and a defined response to bad sizes so the driver never hangs | DONE 2 cycles after an invalid START; BUSY 5489 cycles for 16 x 16 | A driver polling a flag that never rises hangs the device | REQ-FUNC-006, REQ-REG-003 | ASM-001 |
| FEAT-004 | Course evaluation of Implementation A versus C on the same SoC | Identical data, program structure and result check | 2 image sizes (8 x 8, 16 x 16), seed 20261109 | Speed-up figures would compare different work | REQ-INT-002 | Project_Milestone_1_VI.pdf |

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Applicable clauses | Authority / notes |
|---|---|---|---|
| REF-001 | Project_Milestone_1_VI.pdf, EE3215 SoC Milestone 1 (HCMUT, lecturer Hieu Nguyen), in `doc/spec/source/` | Implementation C, CONV register map, data formats, required tests and measurements | Course requirement, highest authority |
| REF-002 | riscv_soc_software_only_design_spec.pdf, in `doc/spec/source/` | SoC architecture, memory map, MMIO groups | Platform architecture |
| REF-003 | Module source specifications in `doc/spec/source/`: conv_mmio_spec.pdf, ctrl_status_spec.pdf, mul_core_spec.pdf, conv_core_spec.pdf, soc_top_spec.pdf | Register behavior, interface names, hierarchy names | Reference design; conv_core architecture replaced by DEC-002 |
| REF-004 | Implementation A project `riscv_soc_software_only` (rtl/, software/impl_a.S, tb/, sim/) | Reused RTL, DMEM layout, test environment | Platform and test baseline |
| REF-005 | The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA, RV32I Base Integer Instruction Set version 2.1 | RV32I instructions used by program C | ISA |
| REF-006 | IEEE 1364-2005 Verilog | Synthesizable subset | RTL and testbench language |

### 2.2 Source-of-truth and conflict handling

1. REF-001 decides the function, the register map and the required measurements of Implementation C.
2. The user instruction of 2026-11-13 decides the accelerator architecture: loop control with exactly one multiplier doing all arithmetic products (DEC-002); it overrides the pipelined architecture of conv_core_spec.pdf.
3. REF-002 and REF-004 decide the platform; the reused modules are not changed.
4. This specification decides every behavior that the references leave open and records the decision in section 20.

**Naming rule:** the user's project naming rule (option B of R-026): `riscv_soc_conv3x3/CLAUDE.md` section "Naming" together with the names of the reused Implementation A platform, path `/home/nhquan/Project/Colleague_project/riscv_soc_conv3x3/CLAUDE.md`, version of 2026-11-13. Ports use `i_` / `o_` prefixes as in the reused RTL (`i_clk`, `i_rst_n`, `i_reset`), registers end in `_q`, instances are `u_` plus the role, generate blocks `g_` plus a name; the hierarchy names `g_conv.u_conv`, `u_cs`, `u_core`, `u_core.u_mul` are mandatory (REF-003).

### 2.3 Compliance declaration

| Standard | Revision / profile | Role implemented | Options | Deviations |
|---|---|---|---|---|
| RV32I (REF-005) | 2.1, base integer only | Software of the reused CPU | No M extension, no compressed instructions | None |
| Project MMIO bus (REF-002) | Single-cycle word bus of Implementation A | CONV is a slave of group 2 | Word accesses only | None |
| VLSIT microspec template | 22 sections | This document | Register map in section 11 instead of a CSR workbook | DEC-001 |

## 3. Requirements and traceability

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-FUNC-001 | The accelerator shall compute $C[r][c] = \sum_{i=0}^{2}\sum_{j=0}^{2} K[i][j] \cdot IMG[r+i][c+j]$ for $0 \le r < H-2$, $0 \le c < W-2$ (valid, stride 1, no kernel flip) with IMG u8, K s8 and C s32. | REF-001 | CFG-C | Simulation |
| REQ-FUNC-002 | The accelerator shall support every W and H from 3 to 16, including 8 x 8 and 16 x 16, with row-major image, kernel and output indexing. | REF-001 | CFG-C | Simulation |
| REQ-FUNC-003 | The accelerator shall contain exactly one hardware multiplier (`u_core.u_mul`), which shall compute every product, one per kernel tap: 9 x N products per run for N = (W-2)(H-2). | REF-001, user 2026-11-13 | CFG-C | Simulation, inspection |
| REQ-FUNC-004 | The core shall be a loop-control FSMD with row, column and tap counters, incremental address generation (no multiplier in the address path) and one 32-bit accumulator; it shall not be a MAC array. | REF-001, user 2026-11-13 | CFG-C | Inspection, simulation |
| REQ-FUNC-005 | The core shall write each output value once, in row-major order, to output index $r \cdot (W-2) + c$: N writes per run. | REF-001 | CFG-C | Simulation |
| REQ-FUNC-006 | A START with W or H outside 3..16 (compared over all 32 bits) shall perform no product and no output write and shall set DONE two cycles after the START cycle. | DEC-004 | CFG-C | Simulation |
| REQ-REG-001 | The accelerator shall decode word offsets 0 to 9 of group 2 as in section 11.1; `o_hit` shall be 1 exactly for offsets 0 to 9; other offsets shall read 0 and ignore writes. | REF-001, REF-003 | CFG-C | Simulation |
| REQ-REG-002 | A write of CONV_CTRL with bit 0 = 1 while BUSY = 0 shall start one run; CONV_CTRL shall read 0; a START while BUSY = 1 shall be ignored. | REF-003 | CFG-C | Simulation |
| REQ-REG-003 | CONV_STATUS shall read {DONE, BUSY} in bits 1:0; BUSY shall be 1 from the cycle after an accepted START until the run ends; DONE shall be set when BUSY clears and cleared by the next accepted START. | REF-001, REF-003 | CFG-C | Simulation |
| REQ-REG-004 | IMG_WIDTH, IMG_HEIGHT, IMG_ADDR, KER_ADDR and OUT_ADDR shall store and read back all 32 bits; W and H shall be sampled at START. | REF-003 | CFG-C | Simulation |
| REQ-REG-005 | A write of IMG_DATA (KER_DATA) shall store bits 7:0 at IMG_ADDR (KER_ADDR) and increment the pointer, only when BUSY = 0 and the pointer is below 256 (9); otherwise it shall be ignored without increment. | REF-003 | CFG-C | Simulation |
| REQ-REG-006 | A read of IMG_DATA shall return the addressed pixel zero-extended and a read of KER_DATA the addressed coefficient sign-extended, 0 when out of range, without changing the pointer. | REF-003 | CFG-C | Simulation |
| REQ-REG-007 | A read of OUT_DATA shall return the output at OUT_ADDR and increment OUT_ADDR when the access is a CPU load (`i_re`), BUSY = 0 and OUT_ADDR is below 196; otherwise it shall return 0 without increment. | REF-003 | CFG-C | Simulation |
| REQ-ERR-001 | Data writes and OUT_DATA reads while BUSY shall not corrupt the running computation or its result. | DEC-004 | CFG-C | Simulation |
| REQ-RESET-001 | The active-high asynchronous reset shall clear all registers, BUSY, DONE and the FSM at once; the image, kernel and output memories shall keep their content. | REF-003 | CFG-C | Simulation |
| REQ-IF-001 | `soc_top` shall keep the ports and parameters of Implementation A, instantiate `conv_mmio` as `g_conv.u_conv` when `ENABLE_CONV = 1`, and keep the tie-off of `ENABLE_CONV = 0`. | REF-003, REF-004 | All | Simulation, inspection |
| REQ-PERF-001 | BUSY shall last exactly 28N + 1 cycles and the compute latency from the START cycle to the first cycle with DONE = 1 shall be 28N + 2 cycles (1010 for 8 x 8, 5490 for 16 x 16). | DEC-003 | CFG-C | Simulation |
| REQ-PERF-002 | Program C shall use 3 + W*H + 1 + 9 + 1 + 1 + N CONV accesses without the DONE polls (115 for 8 x 8, 467 for 16 x 16). | REF-001, REF-003 | CFG-C | Simulation |
| REQ-PERF-003 | The end-to-end cycles of program C shall be measured and compared with Implementation A on the same data. | REF-001 | CFG-C | Simulation, analysis |
| REQ-INT-001 | Program C shall use the DMEM layout, result check and LED report of Implementation A: C at 0x120, compare with GOLDEN at 0x430, status at 0x008, LED_OUT[0] = 1 on PASS. | REF-004 | CFG-C | Simulation |
| REQ-INT-002 | Tests TC_SOC_TOP_001 and TC_SOC_TOP_002 shall use DMEM images bit-identical to those of Implementation A. | User 2026-11-13 | CFG-C | Simulation, inspection |
| REQ-VER-001 | The regression shall cover 8 x 8 and 16 x 16 images, at least one random image and at least three kernels including negative coefficients, and every test shall pass. | REF-001 | CFG-C | Simulation |
| REQ-RTL-001 | The new RTL shall be Verilog-2005 without the `*` operator, without signed declarations and without simulation-only constructs, and shall compile without errors or warnings. | DEC-005 | All | Lint |

## 4. Features and configurations

| Configuration ID | Enabled features | Disabled features | Interfaces / widths | Intended use | Verification target |
|---|---|---|---|---|---|
| CFG-C | FEAT-001 to FEAT-004 (`ENABLE_CONV = 1`, default) | MUL slot (`ENABLE_MUL = 0`) | 32-bit data bus, 6-bit CONV word offset | Implementation C | Full regression of section 15 |
| CFG-A | Platform only (`ENABLE_CONV = 0`) | CONV and MUL slots | Same ports | Implementation A behavior inside this project | Lint and elaboration (TEST-005) |

With `ENABLE_CONV = 0` the CONV group reads 0 and never hits (tie-off `g_no_conv`). `ENABLE_MUL` other than 0, or `ENABLE_CONV` other than 0 or 1, is illegal: simulation prints an error and stops (`$finish`).

## 5. Architecture

### 5.1 Overview and block responsibilities

| Block | Responsibility | Inputs / outputs | Clock/reset domain | State or storage |
|---|---|---|---|---|
| `u_cpu` (single_cycle) | Runs program C; all loads and stores on the data bus | Instruction fetch, data bus | CLK-SYS, `i_rst_n` | Register file, PC |
| `u_imem` (imem) | Instruction ROM, combinational read | Fetch address / instruction | CLK-SYS | 512 x 32 |
| `u_dec` (mmio_decoder) | Address decode, write/read strobes, read-data select | Data bus, target ports | Combinational | None |
| `u_dmem` (dmem) | Data RAM (layout of section 11.2) | Word address, byte enables | CLK-SYS | 1024 x 32 |
| `u_gpio` (gpio_led) | GPIO input and LED_OUT | MMIO group 0 | CLK-SYS, rst | LED_OUT |
| `g_conv.u_conv` (conv_mmio) | CONV registers, local memories, read-data select; wraps `u_cs` and `u_core` | MMIO group 2 | CLK-SYS, rst | Registers, 3 memories (section 10.5) |
| `u_cs` (ctrl_status) | START pulse, BUSY and DONE | CTRL write, finish | CLK-SYS, rst | `busy_q`, `done_q` |
| `u_core` (conv_core) | Loop-control FSMD: counters, address generation, accumulator, output write | START, W, H, memory read ports | CLK-SYS, rst | FSM and datapath registers |
| `u_core.u_mul` (mul_core) | The single 16 x 16 two's-complement multiplier, latency 2 | Operands, start / product, done | CLK-SYS, rst | Operand and product registers |

### 5.2 Block diagram

Figure 1 shows `soc_top` in configuration CFG-C; figure 2 shows the inside of the accelerator.

![Figure 1. soc_top of Implementation C](figures/soc_block_diagram.svg)

Source: [figures/soc_block_diagram.drawio](figures/soc_block_diagram.drawio), description [figures/soc_block_diagram.json](figures/soc_block_diagram.json).

![Figure 2. CONV accelerator conv_mmio](figures/conv_block_diagram.svg)

Source: [figures/conv_block_diagram.drawio](figures/conv_block_diagram.drawio), description [figures/conv_block_diagram.json](figures/conv_block_diagram.json).

### 5.3 Transaction and dataflow

1. The CPU writes IMG_WIDTH and IMG_HEIGHT, sets IMG_ADDR = 0 and stores the W*H pixels to IMG_DATA (one store per pixel, pointer auto-increment), then KER_ADDR = 0 and the nine coefficients to KER_DATA.
2. The CPU writes CONV_CTRL.START = 1. In the same cycle `u_cs.o_start` pulses; from the next cycle BUSY = 1 and `u_core` runs.
3. For each output pixel (row-major) and each tap (kr, kc) the core reads the pixel and coefficient combinationally from the local memories, issues one product to `u_mul`, waits two cycles and adds the product to the accumulator. After tap 8 it writes the accumulator to the output memory and moves to the next window.
4. After the last output the core pulses `o_finish`; BUSY clears and DONE sets. The CPU polls CONV_STATUS until DONE = 1.
5. The CPU sets OUT_ADDR = 0 and loads N values from OUT_DATA (auto-increment), storing them to C in DMEM; it then runs the comparison and LED report of Implementation A.

### 5.4 Invariants

- BUSY and DONE are never 1 in the same cycle.
- `u_mul.i_start` and the output write occur only while BUSY = 1; exactly 9N products and N output writes per valid run.
- At most one product is in flight: the core issues the next product only after the previous `o_done`.
- `tap_q = 3 * kr_q + kc_q` and `pix_idx_q = base_q + kr_q * W + kc_q` in every S_MUL / S_WAIT cycle.
- The CPU never writes image, kernel or output memory while BUSY = 1 (writes are dropped).

## 6. External interfaces and ports

### 6.1 Interface inventory

| Interface ID | Type and revision | Role | Direction at IP boundary | Clock domain | Required / optional | Configurations |
|---|---|---|---|---|---|---|
| IF-001 | Clock and reset of `soc_top` | Sink | Input | CLK-SYS | Required | All |
| IF-002 | GPIO pins and LED of `soc_top` | Peripheral | Input / output | CLK-SYS | Required | All |
| IF-003 | Debug outputs of `soc_top` | Observation | Output | CLK-SYS | Required | All |
| IF-004 | CONV MMIO slave of `conv_mmio` (project single-cycle word bus) | Slave of group 2 | Input / output | CLK-SYS | Required | CFG-C |

### 6.2 Complete port list

`soc_top` (unchanged from Implementation A):

| Port | Direction | Width | Meaning (function) | Clock domain | Signal type | Reset / idle value | Timing / sampling | Configurations |
|---|---|---:|---|---|---|---|---|---|
| i_clk | Input | 1 | System clock of CPU, memories, GPIO and CONV | CLK-SYS | clock | Free running | Rising edge active | All |
| i_rst_n | Input | 1 | System reset, active low; `rst = ~i_rst_n` drives GPIO and CONV | async | reset (active low, asynchronous assertion) | 0 during reset | Released at posedge + 1 by the testbench | All |
| i_gpio_pins | Input | 32 | GPIO input pins read through MMIO group 0 | CLK-SYS | data (valid when read by a CPU load) | 0 | Sampled by the read | All |
| o_led | Output | 32 | LED_OUT register; bit 0 = PASS reported by program C | CLK-SYS | level | 0 | Changes after a CPU store | All |
| o_pc_debug | Output | 32 | Current PC (halt detection by the testbench) | CLK-SYS | data (valid every cycle outside reset) | 0 | Changes after each rising edge | All |
| o_insn_vld | Output | 1 | 1 when the fetched word is a supported RV32I instruction | CLK-SYS | level | 1 | Combinational | All |

`conv_mmio` (accelerator boundary, instance `g_conv.u_conv`):

| Port | Direction | Width | Meaning (function) | Clock domain | Signal type | Reset / idle value | Timing / sampling | Configurations |
|---|---|---:|---|---|---|---|---|---|
| i_clk | Input | 1 | Clock of registers, memories and core | CLK-SYS | clock | Free running | Rising edge active | CFG-C |
| i_reset | Input | 1 | Reset, active high (`rst` of `soc_top`) | async | reset (active high, asynchronous) | 1 during reset | Clears registers at once | CFG-C |
| i_we | Input | 1 | CPU store to group 2 | CLK-SYS | pulse (1 cycle per store) | 0 | Write takes effect at the rising edge ending the cycle | CFG-C |
| i_re | Input | 1 | CPU load from group 2; qualifies the OUT_DATA side effect | CLK-SYS | pulse (1 cycle per load) | 0 | Pointer increment at the rising edge ending the cycle | CFG-C |
| i_off | Input | 6 | Word offset `addr[7:2]` | CLK-SYS | data (valid with i_we or i_re) | 0 | Combinational decode | CFG-C |
| i_wdata | Input | 32 | Store data | CLK-SYS | data (valid with i_we) | 0 | Sampled at the rising edge | CFG-C |
| o_rdata | Output | 32 | Read data of the addressed register | CLK-SYS | data (valid with i_re) | 0 | Combinational from `i_off` and state | CFG-C |
| o_hit | Output | 1 | 1 when `i_off` is 0 to 9 (used by the decoder for the unmapped flag) | CLK-SYS | level | 1 for offset 0 | Combinational | CFG-C |

### 6.3 Protocol behavior

The project bus is the single-cycle data bus of Implementation A: one access per instruction, no wait states, read data combinational in the same cycle, write and read side effects at the rising edge that ends the cycle. CONV accepts word accesses only; the decoder flags a sub-word MMIO access (`o_mmio_subword`) for the testbench.

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| Word store to offset 0..9 | Register / memory update per section 11.1 | Store while BUSY to IMG_DATA / KER_DATA | Ignored, pointer unchanged | REQ-REG-005, REQ-ERR-001 |
| Word load from offset 0..9 | Register value per section 11.1 | Load of OUT_DATA while BUSY | Returns 0, pointer unchanged | REQ-REG-007, REQ-ERR-001 |
| Offset 10..63 | None | Any access | `o_hit = 0`, reads 0, writes ignored | REQ-REG-001 |
| START | CTRL bit 0 = 1 with BUSY = 0 | START while BUSY | Ignored | REQ-REG-002 |

### 6.4 Interrupts and events

| Signal/event | Polarity | Assert condition | Clear/deassert condition | Mask/priority | Crossing | Reset state |
|---|---|---|---|---|---|---|
| DONE (CONV_STATUS bit 1, polled) | Active high | Run finished (valid or invalid size) | Next accepted START or reset | N/A: no interrupt line, the CPU polls | None | 0 |

## 7. Clock, reset, and power

### 7.1 Clock domains

| Domain | Clock port | Edge | Frequency range | Source | Relationship to other clocks | Gating policy |
|---|---|---|---|---|---|---|
| CLK-SYS | i_clk | Rising | 50 MHz in simulation (20 ns period); FPGA target not part of this milestone | Testbench / board oscillator | Single clock | No gating |

### 7.2 CDC and RDC

| Crossing ID | From → to | Signals | Structure | Reset handling | Constraints / verification |
|---|---|---|---|---|---|
| CDC-001 | None | N/A: the SoC has one clock domain | None | Single reset | Not applicable to this design |

### 7.3 Reset domains and sequencing

| Reset ID | Port | Polarity / assertion | Sync or async | Scope | Deassertion | Reset value |
|---|---|---|---|---|---|---|
| RST-SYS | i_rst_n (soc_top), i_reset = ~i_rst_n (conv_mmio) | Active low at soc_top, active high at conv_mmio | Asynchronous assertion; release at posedge + 1 by the environment | CPU, GPIO, all CONV registers, BUSY/DONE, FSM, multiplier registers | Testbench releases after RESET_CYCLES edges | Registers 0, FSM S_IDLE; memories not reset |

Image, kernel and output memories have no reset (REQ-RESET-001); their content is valid only after the CPU writes it (image, kernel) or after DONE (output). A reset during a run aborts the run without DONE.

### 7.4 Power intent (if applicable)

N/A: single always-on domain; no retention or isolation in this teaching SoC.

## 8. Parameters and elaboration configurations

The project keeps the parameter names of Implementation A (DEC-005); the VLSIT `PARA_` naming is not applied.

| Parameter | Purpose | Default | Legal values / range | Dependencies / invalid combinations | Effect |
|---|---|---|---|---|---|
| ENABLE_MUL | MUL accelerator slot (Implementation B) | 0 | 0 only | Other values stop simulation with an error | Tie-off `g_no_mul` |
| ENABLE_CONV | CONV accelerator slot | 1 | 0 or 1 | Other values stop simulation with an error | 1: `g_conv.u_conv`; 0: tie-off `g_no_conv` |
| IMEM_INIT_FILE | `$readmemh` file of the instruction ROM | "imem.hex" | File path or "" | Testbench passes "" and loads by hierarchy | Program image |
| DMEM_INIT_FILE | `$readmemh` file of the data RAM | "" | File path or "" | Same | Data image |

| Configuration | Parameter overrides | Features/interfaces | Expected hierarchy | Elaboration/lint/synthesis target |
|---|---|---|---|---|
| CFG-C | ENABLE_CONV = 1 | FEAT-001 to FEAT-004 | `soc_top/g_conv/u_conv/{u_cs, u_core/u_mul}` | `make -C sim lint TOP=soc_top`; regression |
| CFG-A | ENABLE_CONV = 0 | Platform only | `soc_top/g_no_conv` | Elaboration |

## 9. Data representation and arithmetic

All vectors are unsigned in RTL; signed meaning is produced by explicit sign extension (no signed declarations, REQ-RTL-001).

| Quantity | Width | Encoding / range | Extension / truncation | Overflow / invalid behavior |
|---|---:|---|---|---|
| Pixel IMG | 8 | Unsigned 0..255 | Zero-extended to 16 bits for the multiplier; IMG_DATA read zero-extended to 32 | Bits 31:8 of a write ignored |
| Coefficient K | 8 | Two's complement -128..127 | Sign-extended to 16 bits for the multiplier; KER_DATA read sign-extended to 32 | Bits 31:8 of a write ignored |
| Product | 32 | Two's complement, $-128 \cdot 255 \ldots 127 \cdot 255$ | Exact 16 x 16 product | Cannot overflow |
| Accumulator / output C | 32 | Two's complement, $|C| \le 9 \cdot 128 \cdot 255 = 293760$ | None | Cannot overflow (needs 20 bits) |
| W, H | 32 | Valid 3..16 | Bits 4:0 latched at START when valid | Invalid → REQ-FUNC-006 |
| IMG_ADDR / KER_ADDR / OUT_ADDR | 32 | Valid below 256 / 9 / 196 | Low bits index the memory | Out of range → access ignored / read 0 |
| CONV_STATUS | 32 | bit 0 BUSY, bit 1 DONE, bits 31:2 zero | None | Never 0x3 |

**Multiplier (`mul_core`).** With $b = -b_{15} 2^{15} + \sum_{i=0}^{14} b_i 2^i$, the product is formed from 16 partial products $pp_i = b_i \cdot (a_{ext} \ll i)$ ($a_{ext}$ = a sign-extended to 32 bits) and a 4-level adder tree in which the last row is subtracted: level 1 adds pairs and computes $pp_{14} - pp_{15}$, levels 2 to 4 add the sums. Arithmetic is modulo $2^{32}$, exact for 16 x 16. Stage 1 registers the operands at `i_start`, stage 2 registers the product; `o_done` pulses two cycles after `i_start`.

## 10. Detailed functional behavior

### 10.1 Modes and state transitions

`ctrl_status`: `o_start = i_ctrl_wr & i_ctrl_start & ~busy_q`; on `o_start` BUSY←1, DONE←0; on `i_finish` with BUSY = 1, BUSY←0, DONE←1.

`conv_core` FSM (3-bit `state_q`):

| Mode/state | Entry condition | Behavior | Exit condition | Outputs / side effects |
|---|---|---|---|---|
| S_IDLE | Reset, or after S_FINISH | Waits for START | START and size valid → S_MUL (latch W, H; clear counters, base, indices, accumulator); START and size invalid → S_FINISH | None |
| S_MUL | From S_IDLE, from S_WAIT (next tap) or from S_WRITE (next window) | Pixel `img[pix_idx_q]` and coefficient `ker[tap_q]` are read combinationally and sent to the multiplier | Always → S_WAIT | `u_mul.i_start = 1` |
| S_WAIT | From S_MUL | Waits for the product (2 cycles) | `o_done`: acc += product; tap 8 → S_WRITE; else tap + 1, kc + 1 and pix_idx + 1 (kc ≠ 2) or kc = 0, kr + 1, pix_idx + W − 2 (kc = 2) → S_MUL | None |
| S_WRITE | Tap 8 accumulated | Writes acc to `out_mem[out_idx_q]`; out_idx + 1; acc, tap, kr, kc cleared | Not last column → S_MUL (col + 1, base + 1, pix_idx = base + 1); last column, not last row → S_MUL (col = 0, row + 1, base + 3, pix_idx = base + 3); last output → S_FINISH | `o_out_we = 1` |
| S_FINISH | Last output written or invalid size | One-cycle finish | Always → S_IDLE | `o_finish = 1` |

### 10.2 Operations

| Operation ID | Inputs / preconditions | Processing semantics | Result / completion | Latency / ordering |
|---|---|---|---|---|
| OP-001 START | CONV_CTRL write, bit 0 = 1, BUSY = 0, valid W and H | `o_start` pulse; core leaves S_IDLE | BUSY = 1 from the next cycle, DONE = 0 | First product issued 1 cycle after START |
| OP-002 PIXEL | Core running | Nine taps (S_MUL, S_WAIT, S_WAIT), then S_WRITE | One output value written at index $r(W-2)+c$ | 28 cycles per output, row-major order |
| OP-003 FINISH | Last output written | S_FINISH, `o_finish` | BUSY = 0, DONE = 1 | BUSY 28N + 1 cycles; DONE at START + 28N + 2 |
| OP-004 START with invalid size | W or H outside 3..16 | No computation | DONE, output memory unchanged | DONE at START + 2 |
| OP-005 LOAD | IMG_DATA / KER_DATA write | Store bits 7:0, pointer + 1 (BUSY = 0, in range) | Memory updated | Same cycle (rising edge) |
| OP-006 READ | OUT_DATA load | Return output, pointer + 1 (BUSY = 0, in range) | Output value to the CPU | Combinational read, increment at the rising edge |
| OP-007 RESET | `i_reset` = 1 | Asynchronous clear of registers, flags, FSM | Idle state; memories kept | Immediate |

### 10.3 Cycle-level behavior

**Waveform plan (rule R-024).** The user delegated every design decision to the assistant on 2026-11-13; the plan below (one figure per operation, success and error cases) was chosen under that delegation. Each waveform follows the RTL cycle by cycle and the same behavior is checked by TC_CONV_MMIO_001 and the system tests. One column is one clock cycle; values are those held during the cycle. Figures 3 to 9 are drawn with WaveDrom 3.7.0; each Figure cell shows the image (click it to open the full-size SVG) and the WaveJSON sources are listed under the table.

| Waveform ID | Function / operation | Scenario (success / error / corner) | Signals shown | Figure | Confirmed by user |
|---|---|---|---|---|---|
| WF-001 | OP-001 START and first taps | Success | i_we, i_off, i_wdata[0], o_start, o_busy, o_done, state_q, tap_q, pix_idx_q, acc_q, u_mul.i_start, u_mul.o_done | [![Figure 3. WF-001 OP-001 START and first taps](figures/wf001_start.svg)](figures/wf001_start.svg) | 2026-11-13 (delegated decision) |
| WF-002 | OP-002 output pixel boundary | Success | state_q, tap_q, col_q, pix_idx_q, acc_q, o_out_we, o_out_idx, o_out_data, u_mul.i_start, u_mul.o_done | [![Figure 4. WF-002 OP-002 output pixel boundary](figures/wf002_pixel.svg)](figures/wf002_pixel.svg) | 2026-11-13 (delegated decision) |
| WF-003 | OP-003 finish and DONE poll | Success | state_q, tap_q, o_out_we, o_out_idx, o_finish, o_busy, o_done, i_re, i_off, o_rdata | [![Figure 5. WF-003 OP-003 finish and DONE poll](figures/wf003_finish.svg)](figures/wf003_finish.svg) | 2026-11-13 (delegated decision) |
| WF-004 | OP-004 START with invalid size | Error | i_we, i_off, IMG_WIDTH, o_rdata, o_start, o_busy, o_done, state_q, o_finish, u_mul.i_start, o_out_we | [![Figure 6. WF-004 OP-004 START with invalid size](figures/wf004_invalid.svg)](figures/wf004_invalid.svg) | 2026-11-13 (delegated decision) |
| WF-005 | OP-005 load with auto-increment; write while BUSY | Success and error | i_we, i_re, i_off, i_wdata, o_rdata, img_wr, img_addr_q, busy | [![Figure 7. WF-005 OP-005 load with auto-increment; write while BUSY](figures/wf005_load.svg)](figures/wf005_load.svg) | 2026-11-13 (delegated decision) |
| WF-006 | OP-006 read-out; read while BUSY | Success and error | i_we, i_re, i_off, i_wdata, o_rdata, busy, done, out_addr_q | [![Figure 8. WF-006 OP-006 read-out; read while BUSY](figures/wf006_readout.svg)](figures/wf006_readout.svg) | 2026-11-13 (delegated decision) |
| WF-007 | OP-007 reset during a run | Corner | i_reset, o_busy, o_done, state_q, tap_q, acc_q, IMG_WIDTH, memories | [![Figure 9. WF-007 OP-007 reset during a run](figures/wf007_reset.svg)](figures/wf007_reset.svg) | 2026-11-13 (delegated decision) |

WaveDrom sources (WaveJSON): [WF-001](figures/wf001_start.json), [WF-002](figures/wf002_pixel.json), [WF-003](figures/wf003_finish.json), [WF-004](figures/wf004_invalid.json), [WF-005](figures/wf005_load.json), [WF-006](figures/wf006_readout.json), [WF-007](figures/wf007_reset.json).

Cycle table of one tap (t0 = S_MUL cycle):

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| t0 | Pixel and coefficient read at `pix_idx_q`, `tap_q` | S_MUL; multiplier registers the operands at the end of t0 | `u_mul.i_start = 1` |
| t1 | None | S_WAIT; multiplier forms the product | `u_mul.o_done = 0` |
| t2 | `u_mul.o_done = 1` | S_WAIT; acc += product, indices advance at the end of t2 | Next S_MUL at t3, or S_WRITE after tap 8 |

### 10.4 Arbitration, buffering, and throughput

There is one master (the CPU) and no arbitration. The CPU cannot access the memories while BUSY (writes dropped, OUT_DATA reads 0), so the core owns the memories during a run. The core has one product in flight: initiation interval 3 cycles per tap, 28 cycles per output, 28N + 1 BUSY cycles per run. The multiplier alone could accept one product per cycle; the loop controller deliberately serializes (DEC-002), trading speed for one multiplier and a simple controller.

### 10.5 Memories and storage

| Storage ID | Kind | Depth × width | Ports | Read latency | Write mask | Reset/init | ECC/parity | Implementation |
|---|---|---|---|---|---|---|---|---|
| MEM-001 img_mem | Register array | 256 × 8 | 1 write (CPU), 2 combinational reads (core, CPU) | 0 cycles | None | Not reset | None | Inferred flip-flops / LUT RAM |
| MEM-002 ker_mem | Register array | 9 × 8 | 1 write (CPU), 2 combinational reads | 0 cycles | None | Not reset | None | Inferred flip-flops |
| MEM-003 out_mem | Register array | 196 × 32 | 1 write (core), 1 combinational read (CPU) | 0 cycles | None | Not reset | None | Inferred flip-flops / LUT RAM |

Writers never collide: the CPU writes MEM-001/MEM-002 only while BUSY = 0, the core writes MEM-003 only while BUSY = 1. Indices outside the depth are never written; a CPU read with an out-of-range pointer returns 0.

## 11. Register and programming model

### 11.1 CSR specification source

The register map is defined here and not in a VLSIT CSR workbook (DEC-001): it is fixed by REF-001, the bus is the project MMIO bus (not APB) and the register file is hand-written inside `conv_mmio`. Base address `0x4000_0200` (MMIO group 2), word offset `i_off = addr[7:2]`.

| Item | Specification |
|---|---|
| CSR workbook file | None (DEC-001) |
| Sheet used for this IP | N/A: no workbook, map below |
| Workbook revision / date | N/A: map revision 1.0 of this document, 2026-11-13 |
| CSR generator | N/A: hand-written in `conv_mmio.v` because the bus is not APB |
| CSR module name | `conv_mmio` |
| Register prefix | `CONV_` / `IMG_` / `KER_` / `OUT_` names of REF-001 |
| Asynchronous | 0: one clock `i_clk` |
| APB clock and register clock | N/A: no APB; CLK-SYS |
| Source of `i_protect_en` and `i_slverr_en` | N/A: no APB error response on this bus |

| Offset | Address | Name | Access | Reset | Description |
|---:|---|---|---|---|---|
| 0x00 | 0x4000_0200 | CONV_CTRL | W (reads 0) | 0 | bit 0 START: 1 starts a run when BUSY = 0; other bits ignored |
| 0x04 | 0x4000_0204 | CONV_STATUS | R | 0 | bit 0 BUSY, bit 1 DONE, bits 31:2 zero |
| 0x08 | 0x4000_0208 | IMG_WIDTH | RW | 0 | W, 32 bits stored; valid 3..16 |
| 0x0C | 0x4000_020C | IMG_HEIGHT | RW | 0 | H, 32 bits stored; valid 3..16 |
| 0x10 | 0x4000_0210 | IMG_ADDR | RW | 0 | Image pointer; + 1 on an effective IMG_DATA write |
| 0x14 | 0x4000_0214 | IMG_DATA | RW | N/A: memory, not reset | Write: pixel bits 7:0 to `img_mem[IMG_ADDR]`; read: pixel zero-extended |
| 0x18 | 0x4000_0218 | KER_ADDR | RW | 0 | Kernel pointer; + 1 on an effective KER_DATA write |
| 0x1C | 0x4000_021C | KER_DATA | RW | N/A: memory, not reset | Write: coefficient bits 7:0 to `ker_mem[KER_ADDR]`; read: sign-extended |
| 0x20 | 0x4000_0220 | OUT_ADDR | RW | 0 | Output pointer; + 1 on an effective OUT_DATA read |
| 0x24 | 0x4000_0224 | OUT_DATA | R | N/A: memory, not reset | `out_mem[OUT_ADDR]`; 0 while BUSY or out of range |
| 0x28..0xFC | 0x4000_0228.. | none | none | none | `o_hit = 0`; reads 0, writes ignored |

### 11.2 Software sequences

Program C (`software/impl_c.S`, 59 instructions) uses the DMEM layout of Implementation A: H at 0x000, W at 0x004, status at 0x008 (PASS = 1 written by the testbench, FAIL = 0 written by the program), IMG at 0x010 (1 byte per pixel), K at 0x110 (9 signed bytes), C at 0x120 (words), GOLDEN at 0x430 (words), stack top 0x1000.

```mermaid
flowchart TD
    S01["S01 [M] LED_OUT = 0, read H and W from DMEM"] --> S02["S02 [M] write IMG_WIDTH, IMG_HEIGHT"]
    S02 --> S03["S03 [M] IMG_ADDR = 0; W*H stores to IMG_DATA"]
    S03 --> S04["S04 [M] KER_ADDR = 0; 9 stores to KER_DATA"]
    S04 --> S05["S05 [M] CONV_CTRL.START = 1"]
    S05 --> S06{"S06 [M] CONV_STATUS.DONE = 1 ?"}
    S06 -- no --> S06
    S06 -- yes --> S07["S07 [M] OUT_ADDR = 0; N loads of OUT_DATA stored to C"]
    S07 --> S08{"S08 [M] C[i] = GOLDEN[i] for all i ?"}
    S08 -- "first mismatch" --> S09["S09 [O] status = FAIL (only when a mismatch is found)"]
    S08 -- "all equal" --> S10["S10 [M] LED_OUT = status, halt"]
    S09 --> S10
```

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| S01 | LED_OUT = 0, read H and W | M | CPU store to GPIO, loads from DMEM | N/A: GPIO and DMEM, not CONV registers | Clears the result LED and fetches the image size |
| S02 | Write W and H | M | CPU stores to MMIO group 2 | IMG_WIDTH = W, IMG_HEIGHT = H | Configures the run; sampled at START |
| S03 | Stream the image | M | CPU `lbu` from DMEM, store to MMIO | IMG_ADDR = 0, then IMG_DATA × W*H | Fills `img_mem` row-major with auto-increment |
| S04 | Stream the kernel | M | CPU `lb` from DMEM, store to MMIO | KER_ADDR = 0, then KER_DATA × 9 | Fills `ker_mem` with auto-increment |
| S05 | Start | M | CPU store | CONV_CTRL = 1 (START) | Starts the loop-controlled core |
| S06 | Poll DONE | M | CPU loads | Poll CONV_STATUS until bit 1 (DONE) = 1 | Waits 28N + 2 cycles of computation |
| S07 | Read the output | M | CPU loads from MMIO, stores to DMEM | OUT_ADDR = 0, then OUT_DATA × N | Copies C to 0x120 with auto-increment |
| S08 | Compare | M | CPU loads from DMEM | N/A: DMEM only | Same comparison loop as Implementation A |
| S09 | Report FAIL | O | CPU store to DMEM | N/A: DMEM status word | Taken only at the first mismatch |
| S10 | Report and halt | M | CPU store to GPIO | N/A: LED_OUT of GPIO | LED_OUT[0] = 1 on PASS; `jal x0, halt` |

CONV accesses without polls: 3 (W, H, IMG_ADDR) + W*H + 1 (KER_ADDR) + 9 + 1 (START) + 1 (OUT_ADDR) + N.

### 11.3 CSR connection to the design

| Workbook register.field | Direction at the CSR | Design signal | Clock domain of the signal | Behavior notes |
|---|---|---|---|---|
| CONV_CTRL.START | Control out | `u_cs.i_ctrl_wr`, `i_ctrl_start` → `o_start` | CLK-SYS | Combinational one-cycle pulse in the store cycle |
| CONV_STATUS.BUSY, DONE | Status in | `u_cs.o_status` | CLK-SYS | Set and cleared by hardware only |
| IMG_WIDTH, IMG_HEIGHT | Control out | `u_core.i_width`, `i_height` | CLK-SYS | Sampled by the core at START |
| IMG_ADDR / IMG_DATA | Hardware load (increment) | `img_wr`, `img_mem` | CLK-SYS | Software write of IMG_ADDR wins over the increment (cannot coincide: one access per cycle) |
| KER_ADDR / KER_DATA | Hardware load (increment) | `ker_wr`, `ker_mem` | CLK-SYS | Same as image |
| OUT_ADDR / OUT_DATA | Hardware load (increment) | `out_rd`, `out_mem` | CLK-SYS | Increment qualified by `i_re` |

### 11.4 APB access behavior of the CSR

N/A: the CONV registers are not on APB (DEC-001); the behavior of the project bus is:

| Case | Behavior |
|---|---|
| Normal read or write | Completes in the same cycle, no wait state |
| Write with PSTRB not all ones | N/A: no strobes at the CONV port; the decoder flags a sub-word MMIO access for the testbench |
| Address not word aligned | `addr[1:0]` ignored; the decoder flags a sub-word access |
| Aligned address that is not a register | `o_hit = 0`; read 0; write ignored |
| Non-secure access (PPROT[1] = 1) | N/A: no protection signal on the bus |
| Reserved bits | Read 0; written bits outside the field ignored |
| Reset | Registers 0 at once (asynchronous); memories keep their content |

## 12. Error handling and recovery

| Error ID | Detection condition | Observable response/status | Interrupt | Clear/recovery | Reset behavior |
|---|---|---|---|---|---|
| ERR-001 | START with W or H outside 3..16 | No computation; BUSY 1 cycle, then DONE | None | Write valid sizes and START again | Cleared |
| ERR-002 | IMG_DATA / KER_DATA write while BUSY | Write dropped, pointer unchanged | None | Write again after DONE | Cleared |
| ERR-003 | OUT_DATA read while BUSY | Returns 0, pointer unchanged | None | Read after DONE | Cleared |
| ERR-004 | Pointer out of range (IMG ≥ 256, KER ≥ 9, OUT ≥ 196) | Write dropped / read 0, no increment | None | Rewrite the pointer | Pointer 0 |
| ERR-005 | START while BUSY | Ignored; the run continues | None | None needed | Cleared |
| ERR-006 | Offset 10..63 | `o_hit = 0`, read 0, write ignored; decoder raises `o_unmapped` | None | None | None |

There is no error status bit; the software detects ERR-001 because DONE rises after 2 cycles with an unchanged output memory.

## 13. Performance, power, and area

Measured in simulation (QuestaSim 2021.2, 20 ns clock), seed 20261109, by `tb_soc_top_acc`; Implementation A cycles from the logs of `riscv_soc_software_only` with the same data and the same halt detection.

| Metric ID | Metric | Target / limit | Conditions | Measurement method | Hard / goal |
|---|---|---|---|---|---|
| PPA-001 | Maximum frequency | Not measured: synthesis is outside this milestone (OPEN-003) | None | STA after synthesis | Goal |
| PPA-002 | Area | Not measured (OPEN-003); structure: 1 multiplier (16 partial products, 15 adders), 1 accumulator, 3 small memories | None | Synthesis report | Goal |
| PPA-003 | Dynamic/leakage power | Not measured (OPEN-003) | None | Power analysis | Goal |
| PERF-001 | Compute latency START → DONE | 28N + 2: 1010 cycles (8 x 8), 5490 (16 x 16); measured equal | CFG-C | TC_SOC_TOP_001/002 checks | Hard |
| PERF-002 | CPU ↔ accelerator accesses | 115 (8 x 8), 467 (16 x 16) without polls; with polls 453 and 2298 | Program C | Bus monitor | Hard |
| PERF-003 | End-to-end cycles, reset release to halt | A: 19582 / 105342; C: 1885 / 9292; speed-up 10.4x / 11.3x | 8 x 8 / 16 x 16 | Halt detection in both testbenches | Goal |
| PERF-004 | Accelerator window, first to last CONV access | 1610 (8 x 8), 7897 (16 x 16) cycles | Program C | Bus monitor | Goal |
| PERF-005 | Hardware multipliers | 1 in C (0 in A) | CFG-C | Inspection, product count 9N = 324 / 1764 | Hard |

## 14. RTL implementation contract

### 14.1 Required coding baseline

The new modules follow the coding style of the reused Implementation A RTL and the project rules (DEC-005): Verilog-2005, one module per `.v` file with the module name, ANSI ports with `i_` / `o_` prefixes, `wire` / `reg` vectors without `signed`, no `*` operator, `always @(posedge i_clk or posedge i_reset)` for state with asynchronous active-high reset, continuous assignments for combinational logic, explicit `default` in every `case`, named port connections, `localparam` state encodings, a header comment with function and specification reference, 2-space indentation and English comments. The memories are register arrays without reset in a separate `always @(posedge i_clk)` block. No simulation-only code exists in the new RTL; the parameter check of `soc_top` is inside `translate_off`.

### 14.2 RTL hierarchy

| Module | Responsibility | Parent / instance | Clock/reset domains | Interface |
|---|---|---|---|---|
| soc_top (`rtl/soc_top.v`) | Structural SoC top, CONV slot by generate | Top | CLK-SYS, RST-SYS | Section 6.2 |
| conv_mmio (`rtl/conv_mmio.v`) | Registers, memories, read mux | `soc_top/g_conv/u_conv` | CLK-SYS, `i_reset` | IF-004 |
| ctrl_status (`rtl/ctrl_status.v`) | START / BUSY / DONE | `u_conv/u_cs` | CLK-SYS, `i_reset` | `i_ctrl_wr`, `i_ctrl_start`, `i_finish`, `o_start`, `o_busy`, `o_done`, `o_status` |
| conv_core (`rtl/conv_core.v`) | Loop-control FSMD | `u_conv/u_core` | CLK-SYS, `i_reset` | `i_start`, `i_width`, `i_height`, memory ports, `o_out_*`, `o_finish` |
| mul_core (`rtl/mul_core.v`) | Single multiplier | `u_core/u_mul` | CLK-SYS, `i_reset` | `i_start`, `i_a[15:0]`, `i_b[15:0]`, `o_done`, `o_result[31:0]` |
| single_cycle, imem, dmem, mmio_decoder, gpio_led and their sub-modules | Reused platform (unchanged) | `soc_top/u_cpu`, `u_imem`, `u_dmem`, `u_dec`, `u_gpio` | CLK-SYS | REF-004 |

### 14.3 Synthesis assumptions

| Item | Value / source |
|---|---|
| Top / source file list | `soc_top`, `sim/rtl.f` |
| Frontend version and options | QuestaSim 2021.2 `vlog -lint` + `vopt` (`make -C sim lint TOP=soc_top`); Verilator `--lint-only -Wall` as a second check |
| Parameters/configuration | CFG-C (ENABLE_CONV = 1) |
| Libraries/corners | N/A: no synthesis in this milestone (OPEN-003) |
| Memory flow | Inferred register arrays; `rtl/dmem.v` is the simulation DMEM, `rtl/fpga/dmem.v` the FPGA variant of Implementation A |
| Lint rule configuration | QuestaSim default lint: 0 errors, 0 warnings; Verilator: only PINCONNECTEMPTY warnings on unused outputs of reused code |

## 15. Verification specification

### 15.1 Scope and strategy

Two self-checking testbenches run in the shared QuestaSim environment `sim/` (`make -C sim all TESTNAME=TC_ID`, `./run.csh`, `./report.csh`; regression list `sim/pat.list`):

- **System level** `tb_soc_top` (reused from Implementation A, `ENABLE_CONV = 1`, program C): the golden model `tb_soc_top_model` recomputes C from the IMG and K of the applied DMEM image; the checker compares every CPU comparison, the full C region of the DMEM dump and `o_led`. The added component `tb_soc_top_acc` observes the hierarchy names of REF-003 (`g_conv.u_conv.u_cs`, `u_core`, `u_core.u_mul`) and checks REQ-FUNC-003, REQ-FUNC-005, REQ-PERF-001 and REQ-PERF-002 against closed-form values computed from H and W.
- **Unit level** `tb_conv_mmio` (driver, monitor, model, checker, logger): every cycle `o_rdata` and `o_hit` are compared with the spec model `tb_conv_mmio_model`, so register values, auto-increment and BUSY/DONE timing are checked cycle by cycle.

Data: `sim/script/soc_top_gen_vectors.py` (seed 20261109) assembles program C and writes `doc/database/input/TC_ID/dmem.hex` and `vectors.txt`; TC_SOC_TOP_001/002 are bit-identical to Implementation A (REQ-INT-002).

### 15.2 Requirement-based test plan

| Test ID | Requirements | Scenario / stimulus | Expected result | Test type | Configuration |
|---|---|---|---|---|---|
| TEST-001 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-005, REQ-PERF-001, REQ-PERF-002, REQ-PERF-003, REQ-INT-001, REQ-INT-002, REQ-IF-001, REQ-VER-001 | TC_SOC_TOP_001: program C, random 8 x 8 image, random kernel (same dmem.hex as A) | 36 C values and LED = 1 match the model; 324 products, 36 writes, BUSY 1009, latency 1010, 115 accesses | Directed with random data | CFG-C |
| TEST-002 | Same as TEST-001 | TC_SOC_TOP_002: random 16 x 16 image, random kernel (same dmem.hex as A) | 196 C values, LED = 1; 1764 products, 196 writes, BUSY 5489, latency 5490, 467 accesses | Directed with random data | CFG-C |
| TEST-003 | REQ-FUNC-001, REQ-FUNC-002, REQ-VER-001, REQ-PERF-001, REQ-PERF-002 | TC_SOC_TOP_003: random 16 x 16 image, Laplacian kernel [[-1,-1,-1],[-1,8,-1],[-1,-1,-1]] (third kernel) | As TEST-002 | Directed | CFG-C |
| TEST-004 | REQ-REG-001 to REQ-REG-007, REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-006, REQ-ERR-001, REQ-RESET-001, REQ-PERF-001 | TC_CONV_MMIO_001: reset values and decode; 32-bit register access; load, read-back and range rules; 3 x 3 run (N = 1); 5 x 4 run with accesses and START while BUSY and restart; invalid sizes W = 2, H = 17, W = 0x10005; 16 x 16 runs with all pixels 255 and kernels all -128 and all 127; reset during a run | Every read and every idle cycle equal to the model (466 checks) | Directed | CFG-C |
| TEST-005 | REQ-RTL-001, REQ-IF-001 | `make -C sim lint TOP=soc_top`; Verilator lint; inspection for `*` and `signed` | 0 errors, 0 warnings | Lint / inspection | CFG-C |
| TEST-006 | REQ-FUNC-003, REQ-FUNC-004, REQ-REG-007, REQ-ERR-001, REQ-FUNC-006 | Mutation analysis on a scratch copy: kernel-row index step, multiplier sign row, data write while BUSY, OUT_DATA read while BUSY, size check on 5 bits, START guard | Every mutant except the functionally equivalent START guard is detected | Analysis | CFG-C |

### 15.3 Assertions and coverage

| Property / coverage ID | Intent | Requirements | Checker / source set | Acceptance criterion |
|---|---|---|---|---|
| COV-001 | Code coverage of the accelerator (statements, branches, conditions, expressions, FSM) merged over the regression | REQ-FUNC-004, REQ-VER-001 | `./run.csh cov`, `sim/coverage/summary_report.txt` | Measured: statements 98.4 to 100 %, branches 95.2 to 100 %, FSM states 5 of 5; misses are unreachable (`default` of the FSM, `i_finish` with BUSY = 0, kernel index ≥ 9 in the core read) |
| SVA-001 | BUSY and DONE never both 1; multiplier and output write only while BUSY | REQ-REG-003, REQ-FUNC-003 | Procedural check in `tb_soc_top_acc` (Verilog-2005, no SVA) | No PROTOCOL ERROR in any test |

X policy: comparisons use `===` / `!==`; an X read is a FAIL. The tests never read a memory entry that was not written.

### 15.4 Formal, CDC, and RDC

| Analysis | Scope | Assumptions / constraints | Evaluation method |
|---|---|---|---|
| Formal | Not run: no formal tool in the course flow | None | Simulation coverage instead (COV-001) |
| CDC / RDC | N/A: one clock and one reset | None | Inspection |

## 16. DFT and testability

| Topic | Requirement / decision |
|---|---|
| Scan architecture and scan eligibility | N/A: FPGA/teaching target, no scan insertion |
| Scan/test clocks, controls, reset behavior | N/A: no test mode; the asynchronous reset reaches every flip-flop of the new RTL except the memories |
| Test-mode entry/exit and safe state | N/A: no test mode |
| MBIST, memory repair, LBIST | N/A: memories are register arrays, observable through the MMIO registers |
| Test access, wrappers, test points | All accelerator state is readable through CONV_STATUS, the pointers and the data registers |
| Clock-gating test enable | N/A: no clock gating |
| ATPG constraints and exclusions | N/A: no ATPG in this milestone |
| DFT insertion architecture and generated test artifacts | N/A: none required by REF-001 |

## 17. Physical design and timing integration

### 17.1 Timing constraints and budgets

N/A: not delivered in this milestone; the deliverable is simulated RTL; FPGA implementation and STA are open item OPEN-003. The constraints below describe the intended single-clock setup.

#### 17.1.1 Clock and analysis scenarios

| Clock ID | Port / source object | Primary/generated and master | Period, waveform, phase / ratio | Latency / uncertainty / transition | Clock group / mode | Constraint source |
|---|---|---|---|---|---|---|
| CLK-SYS | `i_clk` of `soc_top` | Primary | 20 ns (50 MHz), 50 % duty | Not specified: no implementation flow yet (OPEN-003) | Single group | Not delivered (OPEN-003) |

#### 17.1.2 Interface timing budgets

| Interface / port group | Direction | Reference clock | External min / max delay | Input transition / output load | IP timing budget | Mode / condition | Constraint source |
|---|---|---|---|---|---|---|---|
| `i_gpio_pins`, `o_led` | Input / Output | CLK-SYS | Not specified: board-level, outside this milestone | Not specified | Not specified | All | Not delivered (OPEN-003) |

The critical path is expected in the single-cycle CPU (fetch, decode, ALU, data bus, read mux); inside the accelerator the longest paths are the 4-level adder tree of `mul_core` (registered on both sides) and the combinational memory read into the multiplier operand registers.

#### 17.1.3 Timing exception inventory

| Exception ID | Type / SDC command | From | Through | To | Value and setup/hold/min/max meaning | Mode / condition | Technical rationale |
|---|---|---|---|---|---|---|---|
| EXC-001 | None | None | None | None | No exception | All | Single synchronous clock domain; no multicycle path is assumed even though the multiplier result is used two cycles after the operands |

### 17.2 Physical assumptions

| Topic | Requirement / assumption |
|---|---|
| Hard/memory macros and views | None; memories inferred |
| Floorplan, placement region, pin placement | N/A: soft RTL |
| Utilization/congestion target | N/A: soft RTL |
| Power intent, clock/reset trees | One clock, one reset |
| High-fanout controls, physical-only cells | `rst` fans out to all accelerator registers |
| ECO/spare cells | N/A: soft RTL |
| Extraction and timing-analysis corners | N/A: no implementation (OPEN-003) |
| Delivery form: RTL/netlist/hardened layout | RTL |

## 18. Security, safety, and reliability

| Topic | Requirement / rationale | Verification method / expected behavior |
|---|---|---|
| Security boundary and threat assumptions | N/A: single bare-metal program on a teaching SoC | None |
| Access control / privilege | N/A: no privilege levels | None |
| Secure clearing / zeroization | N/A: memories keep data through reset by design (REQ-RESET-001) | TEST-004 reset branch |
| Information leakage / side channels | N/A: no secrets processed | None |
| ECC/parity and fault detection | N/A: not required by REF-001 | None |
| Safety goal / integrity level | N/A: no safety function | None |
| Diagnostics, fail-safe state, recovery | Defined responses to bad sizes and bad accesses (section 12); reset returns to idle | TEST-004 |

## 19. Requirement-to-verification traceability

| Requirement ID | RTL module/location | Test/property | Verification method / analysis | Configuration |
|---|---|---|---|---|
| REQ-FUNC-001 | conv_core (S_WAIT accumulate), mul_core | TEST-001, TEST-002, TEST-003, TEST-004 | Simulation against golden models | CFG-C |
| REQ-FUNC-002 | conv_core (dims_ok, last_col, last_row) | TEST-001, TEST-002, TEST-004 | Simulation (3 x 3, 5 x 4, 8 x 8, 16 x 16) | CFG-C |
| REQ-FUNC-003 | conv_core u_mul | TEST-001, TEST-002, TEST-006, SVA-001 | Product count 9N, inspection, mutation | CFG-C |
| REQ-FUNC-004 | conv_core | TEST-006, COV-001 | Inspection, FSM coverage, mutation | CFG-C |
| REQ-FUNC-005 | conv_core S_WRITE | TEST-001, TEST-002 | Write count N and DMEM dump | CFG-C |
| REQ-FUNC-006 | conv_core S_IDLE, S_FINISH | TEST-004, TEST-006 | Simulation, mutation | CFG-C |
| REQ-REG-001 | conv_mmio o_hit, o_rdata | TEST-004 | Simulation | CFG-C |
| REQ-REG-002 | ctrl_status | TEST-004 | Simulation | CFG-C |
| REQ-REG-003 | ctrl_status | TEST-004, SVA-001 | Every-cycle STATUS watch | CFG-C |
| REQ-REG-004 | conv_mmio registers | TEST-004 | Simulation | CFG-C |
| REQ-REG-005 | conv_mmio img_wr, ker_wr | TEST-004 | Simulation | CFG-C |
| REQ-REG-006 | conv_mmio read mux | TEST-004 | Simulation | CFG-C |
| REQ-REG-007 | conv_mmio out_rd | TEST-004, TEST-006 | Simulation, mutation | CFG-C |
| REQ-ERR-001 | conv_mmio busy qualifiers | TEST-004, TEST-006 | Simulation, mutation | CFG-C |
| REQ-RESET-001 | all accelerator modules | TEST-004 | Simulation | CFG-C |
| REQ-IF-001 | soc_top | TEST-001, TEST-005 | Simulation, lint | CFG-C |
| REQ-PERF-001 | ctrl_status, conv_core | TEST-001, TEST-002, TEST-003, TEST-004 | Measured cycle counts | CFG-C |
| REQ-PERF-002 | software/impl_c.S | TEST-001, TEST-002, TEST-003 | Bus access count | CFG-C |
| REQ-PERF-003 | soc_top, program C | TEST-001, TEST-002 | Cycle comparison with Implementation A logs | CFG-C |
| REQ-INT-001 | software/impl_c.S | TEST-001, TEST-002, TEST-003 | Comparison count, LED check | CFG-C |
| REQ-INT-002 | sim/script/soc_top_gen_vectors.py | TEST-001, TEST-002 | `cmp` of dmem.hex and of the output dumps with Implementation A | CFG-C |
| REQ-VER-001 | sim/pat.list | TEST-001, TEST-002, TEST-003, TEST-004 | Regression report | CFG-C |
| REQ-RTL-001 | rtl/ctrl_status.v, mul_core.v, conv_core.v, conv_mmio.v, soc_top.v | TEST-005 | Lint, inspection | All |

## 20. Assumptions, dependencies, and decisions

All design decisions were delegated by the user on 2026-11-13.

| ID | Type | Assumption / dependency / unresolved decision | Technical impact / version / configuration | Resolution / status |
|---|---|---|---|---|
| ASM-001 | Assumption | The real-world applications of section 1.4 are illustrative; the course names no product | Explains the 16 x 16 limit and the polling interface | Closed |
| DEC-001 | Decision | The register map is written in section 11.1, not in a VLSIT CSR workbook (deviation from R-016) | REF-001 fixes the map; bus is not APB; openpyxl is not installed | Closed |
| DEC-002 | Decision | Loop-control FSMD with one multiplier, one product in flight (3 cycles per tap) instead of the pipelined 12-cycle-per-pixel core of conv_core_spec.pdf | 28 cycles per output instead of 12; simpler control; still one multiplier | Closed (user requirement) |
| DEC-003 | Decision | Timing contract: BUSY 28N + 1, DONE at START + 28N + 2 | Testbench model and checks | Closed |
| DEC-004 | Decision | Invalid size: no computation, DONE at START + 2; data writes and OUT_DATA reads while BUSY are ignored / read 0; W, H and pointer writes stay allowed while BUSY (W, H are latched at START) | Defined error behavior | Closed |
| DEC-005 | Decision | Verilog-2005 and the naming of the reused platform (`i_`/`o_`, `i_clk`, `i_rst_n`, parameters `ENABLE_*`) instead of SystemVerilog and the VLSIT `PARA_` / `i_clk_` plus domain names | Consistency with the 29 reused modules and the existing simulation environment | Closed |
| DEC-006 | Decision | The system testbench reads the mandatory hierarchy names of REF-003 for the accelerator measurements (product count, BUSY, latency), as Implementation A already reads `u_dec.o_unmapped` | Required by REF-001 measurements; not a functional check of internals | Closed |
| DEC-007 | Decision | TC_SOC_TOP_003 (Laplacian kernel) added after the two tests of Implementation A so that three kernels including negative values are tested; it does not change the random sequence of TC_SOC_TOP_001/002 | REQ-VER-001 | Closed |
| OPEN-001 | Unresolved decision | The specification is in English only (VLSIT R-005); the project rule asks for bilingual documents | Documentation only | Closed 2026-11-13: Vietnamese companion `riscv_soc_conv3x3_design_spec_VI.md` added (this English version stays normative) |
| OPEN-002 | Unresolved decision | `rtl/fpga_top.v` and the FPGA flow are not adapted for Implementation C | FPGA demonstration | Open |
| OPEN-003 | Unresolved decision | No synthesis: Fmax, area and power of A and C not measured | Milestone may ask for resource comparison | Open |
| DEP-001 | Dependency | QuestaSim 2021.2 and Python 3 for `make gen_data` | Simulation flow | Available |
| DEP-002 | Dependency | Implementation A RTL reused unchanged | Platform | Copied 2026-11-13 |

## 21. Glossary

| Term / acronym | Definition |
|---|---|
| FSMD | Finite-state machine with datapath |
| N | Number of output pixels, (W-2)(H-2) |
| Tap | One kernel position (kr, kc), index kr * 3 + kc |
| MMIO | Memory-mapped input/output |
| BUSY / DONE | Bits 0 / 1 of CONV_STATUS |
| Implementation A / B / C | Software only / one multiplier IP / convolution accelerator (REF-001) |
| Compute latency | Cycles from the START store to the first cycle with DONE = 1 |

## 22. References used to shape this template

1. VLSIT ASIC IP microspec skill (`vlsit-asic-ip-microspec`), template of 22 sections, used for the structure of this document.
2. Arm, [Introducing the Arm architecture](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf): architecture specifications versus product manuals.
3. Synopsys, [What Is Static Timing Analysis?](https://www.synopsys.com/glossary/what-is-static-timing-analysis.html): false-path and multicycle-path concepts.
