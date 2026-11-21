# conv_core – Specification / Đặc tả
Type: block · Parent: conv_mmio · Level: L1

## Function / Chức năng

Loop-control FSMD that computes the valid 3x3 convolution with exactly one multiplier (`u_mul`), one product per kernel tap and one product in flight: row, column and tap counters, incremental address generation (no multiplier in the address path) and one 32-bit accumulator. It reads pixels and coefficients combinationally from the memories of `conv_mmio` and writes each output once, in row-major order, to output index $r \cdot (W-2) + c$. It is not a MAC array and not pipelined.

_VI:_ FSMD điều khiển vòng lặp tính tích chập 3x3 valid với đúng một bộ nhân (`u_mul`), mỗi tap kernel một tích và chỉ một tích đang xử lý: bộ đếm hàng, cột và tap, sinh địa chỉ tăng dần (không có bộ nhân trên đường địa chỉ) và một bộ tích lũy 32 bit. Core đọc pixel và hệ số tổ hợp từ bộ nhớ của `conv_mmio` và ghi mỗi đầu ra đúng một lần, theo thứ tự hàng trước, vào chỉ số $r \cdot (W-2) + c$. Đây không phải mảng MAC và không pipeline.

## Interface

Clock `i_clk` rising edge · Reset `i_reset` active high, asynchronous.

_VI:_ Clock `i_clk` sườn lên · Reset `i_reset` mức cao, bất đồng bộ.

| Port name | Direction | Width | Type | Connects to | Description |
| --- | --- | --- | --- | --- | --- |
| `i_clk` | in | 1 | CLK/RST | conv_mmio.i_clk | Clock |
| `i_reset` | in | 1 | CLK/RST | conv_mmio.i_reset | Asynchronous reset, active high |
| `i_start` | in | 1 | CTRL | ctrl_status.o_start | One-cycle START pulse |
| `i_width` | in | 32 | DATA | conv_mmio (glue: width_q) | IMG_WIDTH, unsigned; checked and latched at START |
| `i_height` | in | 32 | DATA | conv_mmio (glue: height_q) | IMG_HEIGHT, unsigned; checked and latched at START |
| `o_img_idx` | out | 8 | DATA | conv_mmio (glue: img_mem read index) | Image memory read index = `pix_idx_q` |
| `i_img_pix` | in | 8 | DATA | conv_mmio (glue: img_mem[o_img_idx]) | Pixel, unsigned 8 bit |
| `o_ker_idx` | out | 4 | DATA | conv_mmio (glue: ker_mem read index) | Kernel memory read index = `tap_q` |
| `i_ker_coef` | in | 8 | DATA | conv_mmio (glue: ker_mem[o_ker_idx] or 0 when o_ker_idx >= 9) | Coefficient, two's complement 8 bit |
| `o_out_we` | out | 1 | CTRL | conv_mmio (glue: out_mem write enable) | Output write strobe, `state_q == S_WRITE` |
| `o_out_idx` | out | 8 | DATA | conv_mmio (glue: out_mem write index) | Output index = `out_idx_q` |
| `o_out_data` | out | 32 | DATA | conv_mmio (glue: out_mem write data) | Output value = `acc_q`, two's complement 32 bit |
| `o_finish` | out | 1 | CTRL | ctrl_status.i_finish | One-cycle finish pulse, `state_q == S_FINISH` |

## Structure / Cấu trúc

| Instance | Module | Role |
| --- | --- | --- |
| `u_mul` | `mul_core` | The single multiplier; computes every product |

Registers (all reset to 0, `state_q` to S_IDLE):

| Register | Width | Meaning |
| --- | --- | --- |
| `state_q` | 3 | FSM state: S_IDLE = 0, S_MUL = 1, S_WAIT = 2, S_WRITE = 3, S_FINISH = 4 |
| `w_q`, `h_q` | 5 | W and H latched at a valid START (`i_width[4:0]`, `i_height[4:0]`) |
| `row_q`, `col_q` | 4 | Output row 0..H-3, output column 0..W-3 |
| `kr_q`, `kc_q` | 2 | Kernel row and column 0..2 |
| `tap_q` | 4 | Kernel tap 0..8, always `3*kr_q + kc_q` |
| `base_q` | 8 | Image index of the window top-left, `row*W + col` |
| `pix_idx_q` | 8 | Image index of the current tap, `base_q + kr_q*W + kc_q` |
| `out_idx_q` | 8 | Output index, `row*(W-2) + col` |
| `acc_q` | 32 | Accumulator, two's complement; `|C|` <= 293760, cannot overflow |

Combinational helpers:

| Signal | Equation |
| --- | --- |
| `dims_ok` | `(i_width >= 3) & (i_width <= 16) & (i_height >= 3) & (i_height <= 16)`, compared over all 32 bits |
| `last_tap` | `tap_q == 8` |
| `last_col` | `col_q == w_q - 3` |
| `last_row` | `row_q == h_q - 3` |
| `u_mul.i_start` | `state_q == S_MUL` |
| `u_mul.i_a` | `{8'h00, i_img_pix}` (pixel zero-extended to 16 bit) |
| `u_mul.i_b` | `{{8{i_ker_coef[7]}}, i_ker_coef}` (coefficient sign-extended to 16 bit) |

Address generation uses only additions with `w_q` (zero-extended to 8 bit) and small constants; no multiplier.

_VI:_ Sinh địa chỉ chỉ dùng phép cộng với `w_q` (mở rộng 0 lên 8 bit) và hằng nhỏ; không dùng bộ nhân.

## Behavior / Hành vi

FSM transitions (one rising edge per row):

| From | To | Condition | Register updates at the edge |
| --- | --- | --- | --- |
| S_IDLE | S_MUL | `i_start & dims_ok` | `w_q`, `h_q` latched; `row_q`, `col_q`, `kr_q`, `kc_q`, `tap_q`, `base_q`, `pix_idx_q`, `out_idx_q`, `acc_q` = 0 |
| S_IDLE | S_FINISH | `i_start & ~dims_ok` | none |
| S_IDLE | S_IDLE | `~i_start` | none |
| S_MUL | S_WAIT | always | none (multiplier registers its operands) |
| S_WAIT | S_WAIT | `~u_mul.o_done` | none |
| S_WAIT | S_WRITE | `u_mul.o_done & last_tap` | `acc_q` += `u_mul.o_result` |
| S_WAIT | S_MUL | `u_mul.o_done & ~last_tap & (kc_q != 2)` | `acc_q` += product; `tap_q`, `kc_q`, `pix_idx_q` + 1 |
| S_WAIT | S_MUL | `u_mul.o_done & ~last_tap & (kc_q == 2)` | `acc_q` += product; `tap_q` + 1; `kc_q` = 0; `kr_q` + 1; `pix_idx_q` += `w_q` - 2 |
| S_WRITE | S_MUL | `~last_col` | `col_q` + 1; `base_q` + 1; `pix_idx_q` = `base_q` + 1; `out_idx_q` + 1; `acc_q`, `tap_q`, `kr_q`, `kc_q` = 0 |
| S_WRITE | S_MUL | `last_col & ~last_row` | `col_q` = 0; `row_q` + 1; `base_q` + 3; `pix_idx_q` = `base_q` + 3; `out_idx_q` + 1; `acc_q`, `tap_q`, `kr_q`, `kc_q` = 0 |
| S_WRITE | S_FINISH | `last_col & last_row` | `out_idx_q` + 1; `acc_q`, `tap_q`, `kr_q`, `kc_q` = 0 |
| S_FINISH | S_IDLE | always | none |
| any other code | S_IDLE | `default` | none |

- In S_WRITE the core writes `acc_q` (which already holds the 9th product) to `out_mem[out_idx_q]` (`o_out_we` = 1). At the end of the last column of a row `base_q` + 3 equals `(row+1)*W`, the first pixel of the next row.
  - _VI:_ Ở S_WRITE core ghi `acc_q` (đã gồm tích thứ 9) vào `out_mem[out_idx_q]` (`o_out_we` = 1). Ở cột cuối của một hàng, `base_q` + 3 bằng `(row+1)*W`, pixel đầu của hàng kế.
- Timing: one tap = 3 cycles (S_MUL, S_WAIT, S_WAIT – `o_done` arrives 2 cycles after `i_start`); one output = 9 x 3 + 1 = 28 cycles; one valid run = 28N + 1 cycles from the cycle after START through S_FINISH, N = (W-2)(H-2); invalid run = S_FINISH only. Exactly 9N products and N output writes per valid run; none for an invalid size.
  - _VI:_ Timing: một tap = 3 chu kỳ (S_MUL, S_WAIT, S_WAIT – `o_done` đến 2 chu kỳ sau `i_start`); một đầu ra = 9 x 3 + 1 = 28 chu kỳ; một lần chạy hợp lệ = 28N + 1 chu kỳ từ chu kỳ sau START tới hết S_FINISH, N = (W-2)(H-2); lần chạy không hợp lệ chỉ có S_FINISH. Mỗi lần chạy hợp lệ có đúng 9N tích và N lần ghi đầu ra; kích thước không hợp lệ thì không có.
- `i_start` arrives only in S_IDLE (`ctrl_status` blocks START while BUSY), so it is ignored in other states.
  - _VI:_ `i_start` chỉ đến khi ở S_IDLE (`ctrl_status` chặn START khi BUSY), nên các trạng thái khác bỏ qua nó.

## Reset

All registers 0, `state_q` = S_IDLE; `u_mul` is reset by the same `i_reset`.

_VI:_ Mọi thanh ghi về 0, `state_q` = S_IDLE; `u_mul` được reset bởi cùng `i_reset`.
