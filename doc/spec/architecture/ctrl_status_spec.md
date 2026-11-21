# ctrl_status – Specification / Đặc tả
Type: leaf · Parent: conv_mmio · Level: L2

## Function / Chức năng

Generates the one-cycle START pulse for the core and holds the BUSY and DONE flags read through CONV_STATUS.

_VI:_ Tạo xung START một chu kỳ cho core và giữ hai cờ BUSY, DONE được đọc qua CONV_STATUS.

## Interface

Clock `i_clk` rising edge · Reset `i_reset` active high, asynchronous.

_VI:_ Clock `i_clk` sườn lên · Reset `i_reset` mức cao, bất đồng bộ.

| Port name | Direction | Width | Type | Connects to | Description |
| --- | --- | --- | --- | --- | --- |
| `i_clk` | in | 1 | CLK/RST | conv_mmio.i_clk | Clock |
| `i_reset` | in | 1 | CLK/RST | conv_mmio.i_reset | Asynchronous reset, active high |
| `i_ctrl_wr` | in | 1 | CTRL | conv_mmio (glue: i_we & (i_off == 0)) | Write strobe of CONV_CTRL |
| `i_ctrl_start` | in | 1 | CTRL | conv_mmio (glue: i_wdata[0]) | START bit of the store data |
| `i_finish` | in | 1 | CTRL | conv_core.o_finish | One-cycle finish pulse of the core |
| `o_start` | out | 1 | CTRL | conv_core.i_start | One-cycle START pulse, combinational in the store cycle |
| `o_busy` | out | 1 | STATUS | conv_mmio (glue: busy qualifier of img_wr ker_wr out_rd and the OUT_DATA read) | BUSY flag |
| `o_done` | out | 1 | STATUS | conv_mmio (glue: not used directly - DONE is read through o_status) | DONE flag |
| `o_status` | out | 32 | STATUS | conv_mmio (glue: o_rdata at i_off == 1) | CONV_STATUS value `{30'b0, done_q, busy_q}` |

## Behavior / Hành vi

| Signal | Equation / update |
| --- | --- |
| `o_start` | `i_ctrl_wr & i_ctrl_start & ~busy_q` |
| `busy_q` (next) | `o_start` → 1; else `i_finish & busy_q` → 0; else hold |
| `done_q` (next) | `o_start` → 0; else `i_finish & busy_q` → 1; else hold |
| `o_busy`, `o_done` | `busy_q`, `done_q` |
| `o_status` | `{30'b0, done_q, busy_q}` |

- BUSY is 1 from the cycle after an accepted START until the edge that ends the `i_finish` cycle; DONE becomes 1 at that same edge and stays 1 until the next accepted START. BUSY and DONE are never 1 together, so CONV_STATUS never reads 0x3.
  - _VI:_ BUSY bằng 1 từ chu kỳ sau một START được nhận cho tới sườn kết thúc chu kỳ có `i_finish`; DONE lên 1 tại cùng sườn đó và giữ 1 đến START được nhận kế tiếp. BUSY và DONE không bao giờ cùng bằng 1, nên CONV_STATUS không bao giờ đọc ra 0x3.
- A START while BUSY = 1 gives no pulse and is ignored. `i_finish` with BUSY = 0 has no effect.
  - _VI:_ START khi BUSY = 1 không tạo xung và bị bỏ qua. `i_finish` khi BUSY = 0 không có tác dụng.

## Reset

`busy_q` = 0, `done_q` = 0.
