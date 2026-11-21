# mul_core – Specification / Đặc tả
Type: leaf · Parent: conv_core · Level: L1

## Function / Chức năng

The single 16 x 16 two's-complement multiplier of the accelerator, built from shifts and additions (no `*` operator), with a latency of 2 cycles: `o_done` pulses two cycles after `i_start` with `o_result = i_a * i_b` (exact, 32 bit).

_VI:_ Bộ nhân bù hai 16 x 16 duy nhất của accelerator, xây từ phép dịch và phép cộng (không dùng toán tử `*`), latency 2 chu kỳ: `o_done` phát xung hai chu kỳ sau `i_start` với `o_result = i_a * i_b` (chính xác, 32 bit).

## Interface

Clock `i_clk` rising edge · Reset `i_reset` active high, asynchronous.

_VI:_ Clock `i_clk` sườn lên · Reset `i_reset` mức cao, bất đồng bộ.

| Port name | Direction | Width | Type | Connects to | Description |
| --- | --- | --- | --- | --- | --- |
| `i_clk` | in | 1 | CLK/RST | conv_core.i_clk | Clock |
| `i_reset` | in | 1 | CLK/RST | conv_core.i_reset | Asynchronous reset, active high |
| `i_start` | in | 1 | CTRL | conv_core (glue: state_q == S_MUL) | One-cycle request; `i_a`, `i_b` valid in this cycle |
| `i_a` | in | 16 | DATA | conv_core (glue: pixel zero-extended to 16 bit) | Multiplicand, two's complement |
| `i_b` | in | 16 | DATA | conv_core (glue: coefficient sign-extended to 16 bit) | Multiplier, two's complement |
| `o_done` | out | 1 | CTRL | conv_core (glue: S_WAIT exit condition) | One-cycle pulse, 2 cycles after `i_start` |
| `o_result` | out | 32 | DATA | conv_core (glue: acc_q + o_result) | Product, two's complement 32 bit |

## Structure / Cấu trúc

| Stage | Registers | Content |
| --- | --- | --- |
| 1 | `a_q`, `b_q` (16), `valid_q` (1) | At `i_start`: `a_q` = `i_a`, `b_q` = `i_b`; `valid_q` = `i_start` every cycle |
| 2 | `result_q` (32), `done_q` (1) | `result_q` = `prod` when `valid_q`; `done_q` = `valid_q` every cycle |

Product (combinational between the stages), with $b = -b_{15} 2^{15} + \sum_{i=0}^{14} b_i 2^i$ and `a_ext` = `a_q` sign-extended to 32 bit:

| Signal | Equation |
| --- | --- |
| `pp_i`, i = 0..15 | `b_q[i] ? (a_ext << i) : 0` (32 bit) |
| level 1 | `s1_k = pp_{2k} + pp_{2k+1}` for k = 0..6; `s1_7 = pp_14 - pp_15` (the sign row is subtracted) |
| level 2 | `s2_k = s1_{2k} + s1_{2k+1}`, k = 0..3 |
| level 3 | `s3_k = s2_{2k} + s2_{2k+1}`, k = 0..1 |
| level 4 | `prod = s3_0 + s3_1` |

All arithmetic is modulo $2^{32}$, exact for 16 x 16 operands. Suggested S2 grouping: the 16 partial products as one cloud, the adder tree as a 4-level block (to be approved at S2).

_VI:_ Mọi phép tính modulo $2^{32}$, chính xác với toán hạng 16 x 16. Đề xuất gom ở S2: 16 tích riêng thành một cloud, cây cộng thành một khối 4 tầng (người dùng duyệt ở S2).

## Behavior / Hành vi

- `o_done` = `done_q`, `o_result` = `result_q`. With `i_start` at cycle t, `o_done` = 1 and `o_result` = product in cycle t + 2. A new `i_start` may come every cycle (fully pipelined), but `conv_core` issues at most one product in flight.
  - _VI:_ `o_done` = `done_q`, `o_result` = `result_q`. Với `i_start` ở chu kỳ t, `o_done` = 1 và `o_result` = tích ở chu kỳ t + 2. `i_start` mới có thể đến mỗi chu kỳ (pipeline đầy đủ), nhưng `conv_core` chỉ đưa tối đa một tích đang xử lý.
- `o_result` holds its value between products.
  - _VI:_ `o_result` giữ giá trị giữa các lần nhân.

## Reset

`a_q`, `b_q`, `valid_q`, `result_q`, `done_q` = 0.
