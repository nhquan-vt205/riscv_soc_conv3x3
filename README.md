# riscv_soc_conv3x3

Implementation C of EE3215 Milestone 1: the single-cycle RV32I SoC of Implementation A plus a memory-mapped 3x3 convolution accelerator (`conv_mmio`, base `0x4000_0200`). The accelerator is a loop-control FSMD with exactly one hardware multiplier (one product per kernel tap); it is not a MAC array.
_VI:_ Implementation C của Milestone 1 EE3215: SoC RV32I single-cycle của Implementation A cộng accelerator tích chập 3x3 qua MMIO. Accelerator là FSMD điều khiển vòng lặp, dùng đúng một bộ nhân phần cứng (mỗi tap kernel một phép nhân), không phải mảng MAC.

Specification: `doc/spec/riscv_soc_conv3x3_design_spec.md` (normative, English) and `doc/spec/riscv_soc_conv3x3_design_spec_VI.md` (Vietnamese), with figures in `doc/spec/figures/`, are kept outside the repository.
_VI:_ Đặc tả: `doc/spec/riscv_soc_conv3x3_design_spec.md` (bản chuẩn, tiếng Anh) và `doc/spec/riscv_soc_conv3x3_design_spec_VI.md` (tiếng Việt).

## Contents

| Path | Content |
| --- | --- |
| `rtl/conv_mmio.v`, `ctrl_status.v`, `conv_core.v`, `mul_core.v` | New accelerator RTL (Verilog-2005) |
| `rtl/soc_top.v` | SoC top of A with the CONV slot enabled (`ENABLE_CONV = 1`) |
| `rtl/*.v` (other), `rtl/fpga/dmem.v` | Platform of Implementation A, copied unchanged |
| `software/impl_c.S` | Program C: load image and kernel, START, poll DONE, read output, same compare/report as A |
| `tb/tb_soc_top*.v`, `tc/TC_SOC_TOP_00[1-3].v` | System testbench (from A) plus accelerator monitor `tb_soc_top_acc` |
| `tb/tb_conv_mmio*.v`, `tc/TC_CONV_MMIO_001.v` | Unit testbench of the accelerator |
| `sim/` | Simulation environment of A (`Makefile`, `run.csh`, `report.csh`, `pat.list`, `script/`) |

_VI:_ Bốn module accelerator là RTL mới; các module CPU/nền copy nguyên từ A; `soc_top` chỉ bật slot CONV.

## Run

```sh
export PATH=<questasim_install>/bin:$PATH
cd sim
make lint TOP=soc_top              # 0 errors, 0 warnings
make gen_data                      # program C and test data
make all TESTNAME=TC_SOC_TOP_001   # one test
./run.csh cov && ./report.csh      # full regression with coverage
```

_VI:_ Chạy lint, sinh dữ liệu, một test, hoặc cả regression như trên.

## Results (QuestaSim 2021.2, seed 20261109)

| Test | Content | Result |
| --- | --- | --- |
| TC_SOC_TOP_001 | 8x8 image, same DMEM image as A | PASS |
| TC_SOC_TOP_002 | 16x16 image, same DMEM image as A | PASS |
| TC_SOC_TOP_003 | 16x16 image, Laplacian kernel | PASS |
| TC_CONV_MMIO_001 | Accelerator registers, runs, errors, reset (466 checks) | PASS |

| Metric | 8x8 | 16x16 |
| --- | ---: | ---: |
| End-to-end cycles, A (software only) | 19582 | 105342 |
| End-to-end cycles, C | 1885 | 9292 |
| Speed-up | 10.4x | 11.3x |
| Compute latency START to DONE (28N + 2) | 1010 | 5490 |
| CPU-accelerator accesses without polls | 115 | 467 |
| Products by the single multiplier (9N) | 324 | 1764 |

_VI:_ Cả 4 test PASS; C nhanh hơn A khoảng 10-11 lần trên cùng dữ liệu.

## Open items

- `rtl/fpga_top.v` and the FPGA flow are not adapted for C.
- No synthesis: Fmax, area and power not measured.

_VI:_ Chưa làm: fpga_top/FPGA, tổng hợp (Fmax, tài nguyên).
