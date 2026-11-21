# conv_mmio – Specification / Đặc tả
Type: top · Parent: – · Level: L1

## Function / Chức năng

`conv_mmio` is the memory-mapped 3x3 convolution accelerator of Implementation C, a slave of MMIO group 2 (base `0x4000_0200`). It holds the CONV registers, the local image, kernel and output memories with auto-increment pointers, and the read-data mux. It instantiates `ctrl_status` (`u_cs`, START/BUSY/DONE) and `conv_core` (`u_core`, the loop-control FSMD with the single multiplier). The function computed is the valid 3x3 convolution (stride 1, no kernel flip) $C[r][c] = \sum_{i=0}^{2}\sum_{j=0}^{2} K[i][j] \cdot IMG[r+i][c+j]$ for $0 \le r < H-2$, $0 \le c < W-2$, with IMG u8, K s8, C s32 and W, H in 3..16.

_VI:_ `conv_mmio` là accelerator tích chập 3x3 ánh xạ bộ nhớ của Implementation C, slave của nhóm MMIO 2 (base `0x4000_0200`). Module chứa các thanh ghi CONV, bộ nhớ ảnh, kernel và đầu ra cục bộ với con trỏ tự tăng, và bộ chọn dữ liệu đọc. Module instance `ctrl_status` (`u_cs`, START/BUSY/DONE) và `conv_core` (`u_core`, FSMD điều khiển vòng lặp với một bộ nhân duy nhất). Hàm được tính là tích chập 3x3 valid (stride 1, không lật kernel) $C[r][c] = \sum_{i=0}^{2}\sum_{j=0}^{2} K[i][j] \cdot IMG[r+i][c+j]$ với $0 \le r < H-2$, $0 \le c < W-2$, IMG u8, K s8, C s32 và W, H trong 3..16.

## Interface

Clock `i_clk`, rising edge. Reset `i_reset`, active high, asynchronous (driven by `rst = ~i_rst_n` of `soc_top`). Bus: the single-cycle word bus of the project – one access per cycle, no wait state, read data combinational in the same cycle, write and read side effects at the rising edge that ends the cycle. Port names follow the `i_` / `o_` prefix convention of the source (OPEN-001 in `spec_status.md`).

_VI:_ Clock `i_clk`, sườn lên. Reset `i_reset`, mức cao, bất đồng bộ (lấy từ `rst = ~i_rst_n` của `soc_top`). Bus: bus word một chu kỳ của project – mỗi chu kỳ một truy cập, không wait state, dữ liệu đọc tổ hợp trong cùng chu kỳ, tác dụng của ghi và đọc xảy ra ở sườn lên kết thúc chu kỳ. Tên port theo quy ước tiền tố `i_` / `o_` của source (OPEN-001 trong `spec_status.md`).

| Port name | Direction | Width | Type | Connects to | Description |
| --- | --- | --- | --- | --- | --- |
| `i_clk` | in | 1 | CLK/RST | external | System clock CLK-SYS |
| `i_reset` | in | 1 | CLK/RST | external | Asynchronous reset, active high |
| `i_we` | in | 1 | CTRL | external | CPU store to group 2 (1 cycle per store) |
| `i_re` | in | 1 | CTRL | external | CPU load from group 2; qualifies the OUT_DATA side effect |
| `i_off` | in | 6 | CTRL | external | Word offset `addr[7:2]` |
| `i_wdata` | in | 32 | DATA | external | Store data, valid with `i_we` |
| `o_rdata` | out | 32 | DATA | external | Read data of the register at `i_off`; combinational, independent of `i_re` |
| `o_hit` | out | 1 | STATUS | external | 1 when `i_off` is 0..9; combinational |

## Registers / Thanh ghi

Base `0x4000_0200`, word offset `i_off = addr[7:2]`, 32-bit registers, word access only. Offsets 10..63 are unmapped: `o_hit = 0`, read 0, write ignored. Reserved bits read 0; written bits outside a field are ignored.

_VI:_ Base `0x4000_0200`, offset word `i_off = addr[7:2]`, thanh ghi 32 bit, chỉ truy cập word. Offset 10..63 không ánh xạ: `o_hit = 0`, đọc ra 0, ghi bị bỏ qua. Bit dự trữ đọc ra 0; bit ghi ngoài field bị bỏ qua.

| Offset | Name | Bit | Field | Access | Reset | Description |
| --- | --- | --- | --- | --- | --- | --- |
| 0x00 (i_off 0) | CONV_CTRL | 0 | START | W, reads 0 | 0 | 1 starts a run when BUSY = 0 (see `ctrl_status`); other bits ignored |
| 0x04 (i_off 1) | CONV_STATUS | 1:0 | DONE, BUSY | R | 0 | `u_cs.o_status`: bit 0 BUSY, bit 1 DONE, bits 31:2 = 0 |
| 0x08 (i_off 2) | IMG_WIDTH | 31:0 | W | RW | 0 | `width_q`, all 32 bits stored; valid 3..16; sampled by the core at START |
| 0x0C (i_off 3) | IMG_HEIGHT | 31:0 | H | RW | 0 | `height_q`, all 32 bits stored; valid 3..16; sampled at START |
| 0x10 (i_off 4) | IMG_ADDR | 31:0 | PTR | RW | 0 | `img_addr_q`; + 1 on an effective IMG_DATA write |
| 0x14 (i_off 5) | IMG_DATA | 7:0 | PIX | RW | not reset | Write: `img_mem[img_addr_q]` = `i_wdata[7:0]`; read: pixel zero-extended, 0 when `img_addr_q` >= 256 |
| 0x18 (i_off 6) | KER_ADDR | 31:0 | PTR | RW | 0 | `ker_addr_q`; + 1 on an effective KER_DATA write |
| 0x1C (i_off 7) | KER_DATA | 7:0 | COEF | RW | not reset | Write: `ker_mem[ker_addr_q]` = `i_wdata[7:0]`; read: coefficient sign-extended, 0 when `ker_addr_q` >= 9 |
| 0x20 (i_off 8) | OUT_ADDR | 31:0 | PTR | RW | 0 | `out_addr_q`; + 1 on an effective OUT_DATA read |
| 0x24 (i_off 9) | OUT_DATA | 31:0 | C | R | not reset | `out_mem[out_addr_q]`; 0 while BUSY = 1 or when `out_addr_q` >= 196 |

Writes of IMG_WIDTH, IMG_HEIGHT and the three pointers are accepted also while BUSY = 1 (W and H are latched by the core at START, so a run is not affected). A store to a read-only offset (CONV_STATUS, OUT_DATA) is ignored.

_VI:_ Ghi IMG_WIDTH, IMG_HEIGHT và ba con trỏ vẫn được nhận khi BUSY = 1 (W và H được core chốt lúc START nên lần chạy không bị ảnh hưởng). Ghi vào offset chỉ đọc (CONV_STATUS, OUT_DATA) bị bỏ qua.

## Structure / Cấu trúc

| Instance | Module | Role |
| --- | --- | --- |
| `u_cs` | `ctrl_status` | START pulse, BUSY and DONE flags, CONV_STATUS value |
| `u_core` | `conv_core` | Loop-control FSMD with the single multiplier `u_core.u_mul` |

The instance names `u_cs`, `u_core` and `u_core.u_mul` are mandatory (the system testbench reads them).

_VI:_ Tên instance `u_cs`, `u_core` và `u_core.u_mul` là bắt buộc (testbench hệ thống đọc các tên này).

State and storage owned by `conv_mmio`:

| Item | Kind | Width / depth | Reset | Write condition |
| --- | --- | --- | --- | --- |
| `width_q` | register | 32 | 0 | `i_we & (i_off == 2)` |
| `height_q` | register | 32 | 0 | `i_we & (i_off == 3)` |
| `img_addr_q` | register | 32 | 0 | `i_we & (i_off == 4)` loads `i_wdata`; else `img_wr` → + 1 |
| `ker_addr_q` | register | 32 | 0 | `i_we & (i_off == 6)` loads `i_wdata`; else `ker_wr` → + 1 |
| `out_addr_q` | register | 32 | 0 | `i_we & (i_off == 8)` loads `i_wdata`; else `out_rd` → + 1 |
| `img_mem` | register array, no reset | 256 x 8 | not reset | `img_wr`: `img_mem[img_addr_q[7:0]]` = `i_wdata[7:0]` |
| `ker_mem` | register array, no reset | 9 x 8 | not reset | `ker_wr`: `ker_mem[ker_addr_q[3:0]]` = `i_wdata[7:0]` |
| `out_mem` | register array, no reset | 196 x 32 | not reset | `u_core.o_out_we & (o_out_idx < 196)`: `out_mem[o_out_idx]` = `o_out_data` |

A pointer load and its increment cannot occur in the same cycle (one bus access per cycle); the increment is 32-bit wrap-around. The memories are written in a separate `always @(posedge i_clk)` block without reset.

_VI:_ Nạp con trỏ và tăng con trỏ không thể xảy ra cùng chu kỳ (mỗi chu kỳ một truy cập bus); phép tăng là wrap-around 32 bit. Các bộ nhớ được ghi trong một khối `always @(posedge i_clk)` riêng, không reset.

Glue logic (`busy` = `u_cs.o_busy`):

| Signal | Equation |
| --- | --- |
| `img_wr` | `i_we & (i_off == 5) & ~busy & (img_addr_q < 256)` |
| `ker_wr` | `i_we & (i_off == 7) & ~busy & (ker_addr_q < 9)` |
| `out_rd` | `i_re & (i_off == 9) & ~busy & (out_addr_q < 196)` |
| `u_cs.i_ctrl_wr` | `i_we & (i_off == 0)` |
| `u_cs.i_ctrl_start` | `i_wdata[0]` |
| `u_core.i_width` / `i_height` | `width_q` / `height_q` |
| `u_core.i_img_pix` | `img_mem[u_core.o_img_idx]` (combinational) |
| `u_core.i_ker_coef` | `(o_ker_idx < 9) ? ker_mem[o_ker_idx] : 8'h00` (combinational) |
| `o_hit` | `i_off <= 9` |
| `o_rdata` | mux on `i_off` – see below |

`o_rdata` by offset: 0 → 0; 1 → `u_cs.o_status`; 2 → `width_q`; 3 → `height_q`; 4 → `img_addr_q`; 5 → `{24'h0, img_mem[img_addr_q[7:0]]}` if `img_addr_q < 256` else 0; 6 → `ker_addr_q`; 7 → `{{24{c[7]}}, c}` with `c = ker_mem[ker_addr_q[3:0]]` if `ker_addr_q < 9` else 0; 8 → `out_addr_q`; 9 → `out_mem[out_addr_q[7:0]]` if `~busy & (out_addr_q < 196)` else 0; 10..63 → 0. IMG_DATA and KER_DATA reads do not change the pointer and are not blocked by BUSY.

_VI:_ `o_rdata` theo offset như trên. Đọc IMG_DATA và KER_DATA không đổi con trỏ và không bị chặn bởi BUSY.

## Behavior / Hành vi

- **Load (OP-005).** The CPU sets IMG_ADDR, then stores W*H pixels to IMG_DATA; each effective store writes one pixel and increments the pointer at the same rising edge. The same applies to KER_ADDR / KER_DATA (9 coefficients). A data store while BUSY = 1 or with the pointer out of range is dropped without increment.
  - _VI:_ **Nạp (OP-005).** CPU đặt IMG_ADDR rồi ghi W*H pixel vào IMG_DATA; mỗi lần ghi hợp lệ ghi một pixel và tăng con trỏ ở cùng sườn lên. KER_ADDR / KER_DATA (9 hệ số) tương tự. Ghi dữ liệu khi BUSY = 1 hoặc con trỏ ngoài dải bị bỏ, không tăng con trỏ.
- **Start and run (OP-001..OP-004).** A store of CONV_CTRL with bit 0 = 1 while BUSY = 0 makes `u_cs.o_start` pulse in the same cycle; the core runs while BUSY = 1 and owns the memories (CPU writes dropped, OUT_DATA reads 0). Timing contract: BUSY lasts 28N + 1 cycles, DONE is first 1 at START + 28N + 2, N = (W-2)(H-2); an invalid size gives BUSY for 1 cycle and DONE at START + 2.
  - _VI:_ **Khởi động và chạy (OP-001..OP-004).** Ghi CONV_CTRL với bit 0 = 1 khi BUSY = 0 làm `u_cs.o_start` phát xung trong cùng chu kỳ; core chạy khi BUSY = 1 và độc quyền bộ nhớ (CPU ghi bị bỏ, đọc OUT_DATA ra 0). Hợp đồng timing: BUSY kéo dài 28N + 1 chu kỳ, DONE lên 1 lần đầu tại START + 28N + 2, N = (W-2)(H-2); kích thước không hợp lệ cho BUSY 1 chu kỳ và DONE tại START + 2.
- **Read-out (OP-006).** After DONE the CPU sets OUT_ADDR and loads OUT_DATA N times; each load with `i_re` = 1, BUSY = 0 and OUT_ADDR < 196 returns `out_mem[OUT_ADDR]` and increments the pointer at the rising edge.
  - _VI:_ **Đọc kết quả (OP-006).** Sau DONE, CPU đặt OUT_ADDR rồi đọc OUT_DATA N lần; mỗi lần đọc với `i_re` = 1, BUSY = 0 và OUT_ADDR < 196 trả `out_mem[OUT_ADDR]` và tăng con trỏ ở sườn lên.
- Reference waveforms: WF-001..WF-007 in section 10.3 of `doc/spec/riscv_soc_conv3x3_design_spec.md` (figures in `doc/spec/figures/`).
  - _VI:_ Dạng sóng tham chiếu: WF-001..WF-007 ở mục 10.3 của `doc/spec/riscv_soc_conv3x3_design_spec.md` (hình trong `doc/spec/figures/`).

## Reset

`i_reset` = 1 clears at once `width_q`, `height_q`, the three pointers, BUSY, DONE, the core FSM and all core and multiplier registers. `img_mem`, `ker_mem` and `out_mem` keep their content. A reset during a run aborts it without DONE.

_VI:_ `i_reset` = 1 xóa ngay `width_q`, `height_q`, ba con trỏ, BUSY, DONE, FSM của core và mọi thanh ghi của core và bộ nhân. `img_mem`, `ker_mem` và `out_mem` giữ nguyên nội dung. Reset trong lúc chạy hủy lần chạy, không có DONE.

## Coding constraints / Ràng buộc viết code

Verilog-2005, no `*` operator, no `signed` declarations (signed meaning by explicit sign extension), no simulation-only constructs; `always @(posedge i_clk or posedge i_reset)` for state, explicit `default` in every `case`, named port connections.

_VI:_ Verilog-2005, không dùng toán tử `*`, không khai báo `signed` (dấu được tạo bằng mở rộng dấu tường minh), không có cấu trúc chỉ dùng cho mô phỏng; `always @(posedge i_clk or posedge i_reset)` cho trạng thái, `default` tường minh trong mọi `case`, nối port theo tên.
