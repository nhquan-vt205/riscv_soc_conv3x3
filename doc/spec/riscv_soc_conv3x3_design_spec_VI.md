---
document_type: asic_ip_design_specification
document_id: "CONV3X3-SOC-SPEC-VI"
title: "Đặc tả thiết kế CONV3X3 SoC (bản tiếng Việt)"
ip_name: "CONV3X3 SoC (Implementation C)"
version: "1.0"
status: "Đã hiện thực và kiểm chứng bằng mô phỏng"
language: "Verilog-2005 (IEEE 1364-2005)"
rtl_rules: "Quy tắc của project riscv_soc_conv3x3 (CLAUDE.md) và phong cách code của nền Implementation A được dùng lại"
csr_spec: "Không có: bản đồ thanh ghi định nghĩa ở mục 11 (DEC-001)"
companion_of: "riscv_soc_conv3x3_design_spec.md (bản tiếng Anh)"
---

# Đặc tả thiết kế CONV3X3 SoC

> **Mục đích:** hợp đồng thiết kế (normative) của Implementation C thuộc Milestone 1 môn EE3215: SoC RV32I single-cycle của Implementation A được mở rộng thêm một accelerator tích chập 3x3 ánh xạ bộ nhớ (MMIO). Accelerator là một FSMD điều khiển vòng lặp và có đúng một bộ nhân phần cứng.
>
> **Quan hệ với bản tiếng Anh:** tài liệu này là bản dịch đầy đủ của `riscv_soc_conv3x3_design_spec.md`, cùng cấu trúc 22 mục và cùng các mã ID (REQ, TEST, DEC, ...). Bản tiếng Anh là bản chuẩn được công cụ `vlsit_spec_tool.py check` kiểm tra (công cụ không chấp nhận chữ tiếng Việt); nếu hai bản khác nhau, bản tiếng Anh được ưu tiên và bản này phải được sửa theo.
>
> Thuật ngữ yêu cầu: **shall / phải** = bắt buộc và kiểm tra được; **should / nên** = khuyến nghị; **may / có thể** = tùy chọn. Mỗi yêu cầu bắt buộc có một mã REQ, một phương pháp kiểm chứng và một dòng ở mục 19.

## Mục lục

1. [Mục đích, phạm vi và bối cảnh sản phẩm](#1-mục-đích-phạm-vi-và-bối-cảnh-sản-phẩm)
2. [Tài liệu tham chiếu và thứ tự ưu tiên](#2-tài-liệu-tham-chiếu-và-thứ-tự-ưu-tiên)
3. [Yêu cầu và truy vết](#3-yêu-cầu-và-truy-vết)
4. [Tính năng và cấu hình](#4-tính-năng-và-cấu-hình)
5. [Kiến trúc](#5-kiến-trúc)
6. [Giao diện ngoài và cổng](#6-giao-diện-ngoài-và-cổng)
7. [Clock, reset và nguồn](#7-clock-reset-và-nguồn)
8. [Tham số và cấu hình elaboration](#8-tham-số-và-cấu-hình-elaboration)
9. [Biểu diễn dữ liệu và số học](#9-biểu-diễn-dữ-liệu-và-số-học)
10. [Hành vi chức năng chi tiết](#10-hành-vi-chức-năng-chi-tiết)
11. [Thanh ghi và mô hình lập trình](#11-thanh-ghi-và-mô-hình-lập-trình)
12. [Xử lý lỗi và phục hồi](#12-xử-lý-lỗi-và-phục-hồi)
13. [Hiệu năng, công suất và diện tích](#13-hiệu-năng-công-suất-và-diện-tích)
14. [Hợp đồng hiện thực RTL](#14-hợp-đồng-hiện-thực-rtl)
15. [Đặc tả kiểm chứng](#15-đặc-tả-kiểm-chứng)
16. [DFT và khả năng kiểm tra](#16-dft-và-khả-năng-kiểm-tra)
17. [Thiết kế vật lý và tích hợp timing](#17-thiết-kế-vật-lý-và-tích-hợp-timing)
18. [Bảo mật, an toàn và độ tin cậy](#18-bảo-mật-an-toàn-và-độ-tin-cậy)
19. [Truy vết yêu cầu tới kiểm chứng](#19-truy-vết-yêu-cầu-tới-kiểm-chứng)
20. [Giả định, phụ thuộc và quyết định](#20-giả-định-phụ-thuộc-và-quyết-định)
21. [Thuật ngữ](#21-thuật-ngữ)
22. [Tài liệu tham khảo dùng để định hình mẫu](#22-tài-liệu-tham-khảo-dùng-để-định-hình-mẫu)

## 1. Mục đích, phạm vi và bối cảnh sản phẩm

### 1.1 Mục đích và phạm vi

Implementation C tính tích chập 3x3 kiểu valid (stride 1, không lật kernel) của một ảnh 8 bit không dấu kích thước W x H điểm ảnh (mỗi chiều từ 3 đến 16) với kernel 8 bit có dấu, cho kết quả 32 bit có dấu gồm (W-2) x (H-2) điểm. CPU của Implementation A (RV32I single-cycle, không có bộ nhân) vẫn làm việc di chuyển dữ liệu và điều khiển; phần tính toán chuyển sang accelerator CONV `conv_mmio`, ánh xạ tại `0x4000_0200`. Accelerator là dạng phần cứng của vòng lặp lồng nhau trong phần mềm Implementation A: một bộ điều khiển có bộ đếm hàng, cột và vị trí kernel (tap), sinh địa chỉ theo kiểu cộng dồn, một thanh ghi tích lũy 32 bit và đúng **một** bộ nhân phần cứng tính một tích cho mỗi tap. Nó không phải mảng MAC và không phải bộ xử lý pipeline nhiều bộ nhân.

**Bao gồm:** RTL của `conv_mmio`, `ctrl_status`, `conv_core`, `mul_core`; `soc_top` đã chỉnh (bật slot CONV); chương trình C (`software/impl_c.S`); các testbench tự kiểm `tb_soc_top` (mức hệ thống) và `tb_conv_mmio` (mức khối accelerator); bộ sinh dữ liệu test; các phép đo hiệu năng mà milestone yêu cầu.

**Không bao gồm:** RTL của CPU, IMEM, DMEM, bộ giải mã MMIO và GPIO (dùng lại nguyên vẹn từ Implementation A, đã được đặc tả trong project đó); slot MUL (Implementation B, bị buộc hằng); `fpga_top` và luồng FPGA (mục mở OPEN-002); tổng hợp mức cổng, đóng timing và diện tích (mục mở OPEN-003).

### 1.2 Giả định triển khai

| Mục | Đặc tả |
|---|---|
| SoC đích / loại sản phẩm | SoC giảng dạy của môn EE3215 (HCMUT): CPU RV32I single-cycle, ROM lệnh 512 x 32, RAM dữ liệu 1024 x 32, MMIO GPIO/LED, một slot accelerator |
| Công nghệ / thư viện | Mô phỏng bằng QuestaSim 2021.2; mẫu thử FPGA là tùy chọn (ngoài milestone này); không có thư viện ASIC |
| Chế độ hoạt động và tải | Mỗi lệnh START thực hiện một lần tích chập; ảnh tối đa 16 x 16 (256 điểm), đầu ra tối đa 14 x 14 (196 giá trị) |
| Bối cảnh bảo mật / đặc quyền | N/A: một chương trình bare-metal, không có mức đặc quyền |
| Phụ thuộc bên ngoài | Chương trình C trên CPU, nhóm 2 của bộ giải mã MMIO (`addr[11:8] = 2`), clock và reset chung của `soc_top` |

### 1.3 Tóm tắt tính năng

| Mã tính năng | Tính năng | Bắt buộc / tùy chọn | Điều kiện cấu hình | Yêu cầu |
|---|---|---|---|---|
| FEAT-001 | Tích chập valid 3x3 điều khiển vòng lặp với một bộ nhân | Bắt buộc | `ENABLE_CONV = 1` | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-005 |
| FEAT-002 | Giao diện thanh ghi MMIO với bộ nhớ cục bộ cho ảnh, kernel, đầu ra và con trỏ tự tăng | Bắt buộc | `ENABLE_CONV = 1` | REQ-REG-001 đến REQ-REG-007 |
| FEAT-003 | Điều khiển START / BUSY / DONE với hành vi xác định cho kích thước sai và truy cập khi đang BUSY | Bắt buộc | `ENABLE_CONV = 1` | REQ-REG-002, REQ-REG-003, REQ-FUNC-006, REQ-ERR-001 |
| FEAT-004 | Cùng giao diện phần mềm, bố trí dữ liệu và dữ liệu test với Implementation A để so sánh trực tiếp A/C | Bắt buộc | Luôn luôn | REQ-INT-001, REQ-INT-002, REQ-PERF-003 |

### 1.4 Ứng dụng thực tế của các tính năng

Môn học không định nghĩa sản phẩm cụ thể; các ứng dụng dưới đây là giả định (ASM-001) nhằm giải thích các giá trị đã chọn.

| Mã tính năng | Ứng dụng thực tế (hệ thống, sản phẩm ví dụ) | Ứng dụng cần gì từ tính năng | Giá trị điển hình | Hậu quả nếu thiếu hoặc sai | Yêu cầu | Nguồn |
|---|---|---|---|---|---|---|
| FEAT-001 | Tiền xử lý phát hiện biên (Laplacian / Sobel 3x3) trên bộ đệm ô ảnh của vi điều khiển camera giá rẻ, ví dụ bộ kích hoạt chuyển động của camera chuông cửa chạy pin | Tổng 3x3 chính xác của điểm ảnh u8 với trọng số s8, tính bằng phần cứng để CPU được ngủ | Ô 16 x 16, 196 đầu ra, 9 tích mỗi đầu ra, \|tổng\| tối đa 293760 | Tổng sai gây kích hoạt chuyển động giả; vòng lặp phần mềm tốn khoảng 10 lần chu kỳ (mục 13) và năng lượng pin | REQ-FUNC-001, REQ-FUNC-003 | ASM-001 |
| FEAT-002 | Driver firmware của cùng MCU camera, nạp một ô ảnh vào accelerator bằng các lệnh store word | Thanh ghi word đơn giản và con trỏ tự tăng, không cần DMA | 467 truy cập MMIO cho mỗi ô 16 x 16 | Không có tự tăng thì mỗi điểm ảnh cần thêm một lần ghi địa chỉ (khoảng gấp đôi số truy cập bus) | REQ-REG-005, REQ-REG-007 | ASM-001 |
| FEAT-003 | Driver hỏi vòng (polling) của firmware chuông cửa | Cờ DONE giữ nguyên trạng thái và phản hồi xác định cho kích thước sai để driver không bị treo | DONE sau 2 chu kỳ với START không hợp lệ; BUSY 5489 chu kỳ với ảnh 16 x 16 | Driver chờ một cờ không bao giờ lên sẽ làm treo thiết bị | REQ-FUNC-006, REQ-REG-003 | ASM-001 |
| FEAT-004 | Đánh giá Implementation A so với C trên cùng SoC trong môn học | Dữ liệu, cấu trúc chương trình và bước kiểm tra kết quả giống nhau | 2 kích thước ảnh (8 x 8, 16 x 16), seed 20261109 | Hệ số tăng tốc sẽ so sánh hai khối lượng công việc khác nhau | REQ-INT-002 | Project_Milestone_1_VI.pdf |

## 2. Tài liệu tham chiếu và thứ tự ưu tiên

### 2.1 Tài liệu tham chiếu

| Mã | Tài liệu và phiên bản | Phần áp dụng | Thẩm quyền / ghi chú |
|---|---|---|---|
| REF-001 | Project_Milestone_1_VI.pdf, EE3215 SoC Milestone 1 (HCMUT, giảng viên Hieu Nguyen), trong `doc/spec/source/` | Implementation C, bản đồ thanh ghi CONV, định dạng dữ liệu, các test và phép đo bắt buộc | Yêu cầu môn học, thẩm quyền cao nhất |
| REF-002 | riscv_soc_software_only_design_spec.pdf (đặc tả thiết kế RTL của Implementation A, v1.1), trong `doc/spec/source/` | Kiến trúc SoC, bản đồ bộ nhớ, các nhóm MMIO | Kiến trúc nền |
| REF-003 | Đặc tả từng module trong `doc/spec/source/`: conv_mmio_spec.pdf, ctrl_status_spec.pdf, mul_core_spec.pdf, conv_core_spec.pdf, soc_top_spec.pdf | Hành vi thanh ghi, tên giao diện, tên phân cấp | Thiết kế tham khảo; kiến trúc conv_core được thay bằng DEC-002 |
| REF-004 | Project Implementation A `riscv_soc_software_only` (rtl/, software/impl_a.S, tb/, sim/) | RTL dùng lại, bố trí DMEM, môi trường test | Nền tảng và mốc so sánh test |
| REF-005 | The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA, RV32I Base Integer Instruction Set phiên bản 2.1 | Các lệnh RV32I mà chương trình C dùng | ISA |
| REF-006 | IEEE 1364-2005 Verilog | Tập con tổng hợp được | Ngôn ngữ RTL và testbench |

### 2.2 Nguồn chuẩn và xử lý mâu thuẫn

1. REF-001 quyết định chức năng, bản đồ thanh ghi và các phép đo bắt buộc của Implementation C.
2. Yêu cầu của người dùng ngày 2026-11-13 quyết định kiến trúc accelerator: điều khiển vòng lặp với đúng một bộ nhân làm mọi phép nhân (DEC-002); yêu cầu này thay thế kiến trúc pipeline trong conv_core_spec.pdf.
3. REF-002 và REF-004 quyết định nền tảng; các module dùng lại không bị sửa.
4. Đặc tả này quyết định mọi hành vi mà các tài liệu trên bỏ ngỏ và ghi lại quyết định ở mục 20.

**Quy tắc đặt tên (Naming rule):** dùng quy tắc đặt tên của project người dùng (phương án B của R-026): mục "Naming" trong `riscv_soc_conv3x3/CLAUDE.md` cùng với tên của nền Implementation A được dùng lại, đường dẫn `/home/nhquan/Project/Colleague_project/riscv_soc_conv3x3/CLAUDE.md`, phiên bản ngày 2026-11-13. Cổng dùng tiền tố `i_` / `o_` như RTL dùng lại (`i_clk`, `i_rst_n`, `i_reset`), thanh ghi kết thúc bằng `_q`, instance là `u_` cộng vai trò, khối generate là `g_` cộng tên; các tên phân cấp `g_conv.u_conv`, `u_cs`, `u_core`, `u_core.u_mul` là bắt buộc (REF-003).

### 2.3 Tuyên bố tuân thủ

| Chuẩn | Phiên bản / profile | Vai trò hiện thực | Tùy chọn | Sai khác |
|---|---|---|---|---|
| RV32I (REF-005) | 2.1, chỉ base integer | Phần mềm chạy trên CPU dùng lại | Không có extension M, không có lệnh nén | Không |
| Bus MMIO của project (REF-002) | Bus word single-cycle của Implementation A | CONV là slave của nhóm 2 | Chỉ truy cập word | Không |
| Mẫu microspec VLSIT | 22 mục | Tài liệu này | Bản đồ thanh ghi ở mục 11 thay cho workbook CSR | DEC-001 |

## 3. Yêu cầu và truy vết

| Mã | Yêu cầu (phải / nên / có thể) | Nguồn | Áp dụng cho | Phương pháp kiểm chứng |
|---|---|---|---|---|
| REQ-FUNC-001 | Accelerator phải tính $C[r][c] = \sum_{i=0}^{2}\sum_{j=0}^{2} K[i][j] \cdot IMG[r+i][c+j]$ với $0 \le r < H-2$, $0 \le c < W-2$ (valid, stride 1, không lật kernel), IMG là u8, K là s8 và C là s32. | REF-001 | CFG-C | Mô phỏng |
| REQ-FUNC-002 | Accelerator phải hỗ trợ mọi W và H từ 3 đến 16, bao gồm 8 x 8 và 16 x 16, với ảnh, kernel và đầu ra đánh chỉ số theo hàng (row-major). | REF-001 | CFG-C | Mô phỏng |
| REQ-FUNC-003 | Accelerator phải chứa đúng một bộ nhân phần cứng (`u_core.u_mul`), bộ nhân này phải tính mọi tích, mỗi tap một tích: 9 x N tích mỗi lần chạy với N = (W-2)(H-2). | REF-001, người dùng 2026-11-13 | CFG-C | Mô phỏng, kiểm tra mã |
| REQ-FUNC-004 | Lõi phải là FSMD điều khiển vòng lặp với bộ đếm hàng, cột và tap, sinh địa chỉ cộng dồn (không có bộ nhân trên đường địa chỉ) và một thanh ghi tích lũy 32 bit; lõi không được là mảng MAC. | REF-001, người dùng 2026-11-13 | CFG-C | Kiểm tra mã, mô phỏng |
| REQ-FUNC-005 | Lõi phải ghi mỗi giá trị đầu ra đúng một lần, theo thứ tự hàng, vào chỉ số $r \cdot (W-2) + c$: N lần ghi mỗi lần chạy. | REF-001 | CFG-C | Mô phỏng |
| REQ-FUNC-006 | Một START có W hoặc H ngoài khoảng 3..16 (so sánh trên toàn bộ 32 bit) phải không thực hiện phép nhân nào, không ghi đầu ra nào và phải bật DONE hai chu kỳ sau chu kỳ START. | DEC-004 | CFG-C | Mô phỏng |
| REQ-REG-001 | Accelerator phải giải mã các offset word 0 đến 9 của nhóm 2 như mục 11.1; `o_hit` phải bằng 1 đúng với offset 0 đến 9; các offset khác đọc ra 0 và bỏ qua lệnh ghi. | REF-001, REF-003 | CFG-C | Mô phỏng |
| REQ-REG-002 | Ghi CONV_CTRL với bit 0 = 1 khi BUSY = 0 phải khởi động một lần chạy; CONV_CTRL phải đọc ra 0; START khi BUSY = 1 phải bị bỏ qua. | REF-003 | CFG-C | Mô phỏng |
| REQ-REG-003 | CONV_STATUS phải đọc ra {DONE, BUSY} ở bit 1:0; BUSY phải bằng 1 từ chu kỳ sau một START được chấp nhận cho tới khi lần chạy kết thúc; DONE phải được bật khi BUSY xóa và được xóa bởi START được chấp nhận kế tiếp. | REF-001, REF-003 | CFG-C | Mô phỏng |
| REQ-REG-004 | IMG_WIDTH, IMG_HEIGHT, IMG_ADDR, KER_ADDR và OUT_ADDR phải lưu và đọc lại đủ 32 bit; W và H phải được chốt tại START. | REF-003 | CFG-C | Mô phỏng |
| REQ-REG-005 | Ghi IMG_DATA (KER_DATA) phải lưu bit 7:0 vào vị trí IMG_ADDR (KER_ADDR) và tăng con trỏ, chỉ khi BUSY = 0 và con trỏ nhỏ hơn 256 (9); ngược lại lệnh ghi phải bị bỏ qua và không tăng con trỏ. | REF-003 | CFG-C | Mô phỏng |
| REQ-REG-006 | Đọc IMG_DATA phải trả điểm ảnh tại con trỏ được mở rộng không dấu, đọc KER_DATA phải trả hệ số được mở rộng dấu, trả 0 khi con trỏ ngoài phạm vi, và không thay đổi con trỏ. | REF-003 | CFG-C | Mô phỏng |
| REQ-REG-007 | Đọc OUT_DATA phải trả giá trị đầu ra tại OUT_ADDR và tăng OUT_ADDR khi truy cập là lệnh load của CPU (`i_re`), BUSY = 0 và OUT_ADDR nhỏ hơn 196; ngược lại phải trả 0 và không tăng con trỏ. | REF-003 | CFG-C | Mô phỏng |
| REQ-ERR-001 | Lệnh ghi dữ liệu và lệnh đọc OUT_DATA khi đang BUSY không được làm hỏng phép tính đang chạy hoặc kết quả của nó. | DEC-004 | CFG-C | Mô phỏng |
| REQ-RESET-001 | Reset bất đồng bộ tích cực mức cao phải xóa ngay mọi thanh ghi, BUSY, DONE và FSM; bộ nhớ ảnh, kernel và đầu ra phải giữ nguyên nội dung. | REF-003 | CFG-C | Mô phỏng |
| REQ-IF-001 | `soc_top` phải giữ nguyên cổng và tham số của Implementation A, tạo `conv_mmio` với tên `g_conv.u_conv` khi `ENABLE_CONV = 1`, và giữ phần buộc hằng khi `ENABLE_CONV = 0`. | REF-003, REF-004 | Tất cả | Mô phỏng, kiểm tra mã |
| REQ-PERF-001 | BUSY phải kéo dài đúng 28N + 1 chu kỳ và độ trễ tính toán từ chu kỳ START tới chu kỳ đầu tiên có DONE = 1 phải là 28N + 2 chu kỳ (1010 với 8 x 8, 5490 với 16 x 16). | DEC-003 | CFG-C | Mô phỏng |
| REQ-PERF-002 | Chương trình C phải dùng 3 + W*H + 1 + 9 + 1 + 1 + N truy cập CONV không tính các lần hỏi DONE (115 với 8 x 8, 467 với 16 x 16). | REF-001, REF-003 | CFG-C | Mô phỏng |
| REQ-PERF-003 | Số chu kỳ từ đầu tới cuối của chương trình C phải được đo và so sánh với Implementation A trên cùng dữ liệu. | REF-001 | CFG-C | Mô phỏng, phân tích |
| REQ-INT-001 | Chương trình C phải dùng bố trí DMEM, bước kiểm tra kết quả và báo cáo LED của Implementation A: C tại 0x120, so sánh với GOLDEN tại 0x430, trạng thái tại 0x008, LED_OUT[0] = 1 khi PASS. | REF-004 | CFG-C | Mô phỏng |
| REQ-INT-002 | Test TC_SOC_TOP_001 và TC_SOC_TOP_002 phải dùng ảnh DMEM giống từng bit với ảnh của Implementation A. | Người dùng 2026-11-13 | CFG-C | Mô phỏng, kiểm tra mã |
| REQ-VER-001 | Regression phải phủ ảnh 8 x 8 và 16 x 16, ít nhất một ảnh ngẫu nhiên và ít nhất ba kernel trong đó có hệ số âm, và mọi test phải PASS. | REF-001 | CFG-C | Mô phỏng |
| REQ-RTL-001 | RTL mới phải viết bằng Verilog-2005, không dùng toán tử `*`, không khai báo signed, không có cấu trúc chỉ dành cho mô phỏng, và phải biên dịch không lỗi, không cảnh báo. | DEC-005 | Tất cả | Lint |

## 4. Tính năng và cấu hình

| Mã cấu hình | Tính năng bật | Tính năng tắt | Giao diện / độ rộng | Mục đích sử dụng | Mục tiêu kiểm chứng |
|---|---|---|---|---|---|
| CFG-C | FEAT-001 đến FEAT-004 (`ENABLE_CONV = 1`, mặc định) | Slot MUL (`ENABLE_MUL = 0`) | Bus dữ liệu 32 bit, offset word CONV 6 bit | Implementation C | Toàn bộ regression ở mục 15 |
| CFG-A | Chỉ nền tảng (`ENABLE_CONV = 0`) | Slot CONV và MUL | Cùng cổng | Hành vi Implementation A trong project này | Lint và elaboration (TEST-005) |

Với `ENABLE_CONV = 0` nhóm CONV đọc ra 0 và không bao giờ hit (buộc hằng `g_no_conv`). `ENABLE_MUL` khác 0, hoặc `ENABLE_CONV` khác 0 và 1, là không hợp lệ: mô phỏng in lỗi và dừng (`$finish`).

## 5. Kiến trúc

### 5.1 Tổng quan và trách nhiệm từng khối

| Khối | Trách nhiệm | Vào / ra | Miền clock/reset | Trạng thái hoặc lưu trữ |
|---|---|---|---|---|
| `u_cpu` (single_cycle) | Chạy chương trình C; mọi lệnh load và store đi trên bus dữ liệu | Nạp lệnh, bus dữ liệu | CLK-SYS, `i_rst_n` | Tệp thanh ghi, PC |
| `u_imem` (imem) | ROM lệnh, đọc tổ hợp | Địa chỉ nạp / lệnh | CLK-SYS | 512 x 32 |
| `u_dec` (mmio_decoder) | Giải mã địa chỉ, tín hiệu ghi/đọc, chọn dữ liệu đọc | Bus dữ liệu, cổng các đích | Tổ hợp | Không |
| `u_dmem` (dmem) | RAM dữ liệu (bố trí ở mục 11.2) | Địa chỉ word, byte enable | CLK-SYS | 1024 x 32 |
| `u_gpio` (gpio_led) | Đầu vào GPIO và LED_OUT | MMIO nhóm 0 | CLK-SYS, rst | LED_OUT |
| `g_conv.u_conv` (conv_mmio) | Thanh ghi CONV, bộ nhớ cục bộ, chọn dữ liệu đọc; chứa `u_cs` và `u_core` | MMIO nhóm 2 | CLK-SYS, rst | Thanh ghi, 3 bộ nhớ (mục 10.5) |
| `u_cs` (ctrl_status) | Xung START, BUSY và DONE | Ghi CTRL, finish | CLK-SYS, rst | `busy_q`, `done_q` |
| `u_core` (conv_core) | FSMD điều khiển vòng lặp: bộ đếm, sinh địa chỉ, tích lũy, ghi đầu ra | START, W, H, cổng đọc bộ nhớ | CLK-SYS, rst | FSM và thanh ghi datapath |
| `u_core.u_mul` (mul_core) | Bộ nhân bù hai 16 x 16 duy nhất, độ trễ 2 | Toán hạng, start / tích, done | CLK-SYS, rst | Thanh ghi toán hạng và tích |

### 5.2 Sơ đồ khối

Hình 1 là `soc_top` ở cấu hình CFG-C; hình 2 là bên trong accelerator. Các hình dùng chung với bản tiếng Anh.

![Hình 1. soc_top của Implementation C](figures/soc_block_diagram.svg)

Nguồn: [figures/soc_block_diagram.drawio](figures/soc_block_diagram.drawio), mô tả [figures/soc_block_diagram.json](figures/soc_block_diagram.json).

![Hình 2. Accelerator CONV conv_mmio](figures/conv_block_diagram.svg)

Nguồn: [figures/conv_block_diagram.drawio](figures/conv_block_diagram.drawio), mô tả [figures/conv_block_diagram.json](figures/conv_block_diagram.json).

### 5.3 Giao dịch và luồng dữ liệu

1. CPU ghi IMG_WIDTH và IMG_HEIGHT, đặt IMG_ADDR = 0 rồi ghi W*H điểm ảnh vào IMG_DATA (mỗi điểm một lệnh store, con trỏ tự tăng), sau đó đặt KER_ADDR = 0 và ghi chín hệ số vào KER_DATA.
2. CPU ghi CONV_CTRL.START = 1. Ngay trong chu kỳ đó `u_cs.o_start` phát xung; từ chu kỳ kế tiếp BUSY = 1 và `u_core` chạy.
3. Với mỗi điểm đầu ra (theo hàng) và mỗi tap (kr, kc), lõi đọc tổ hợp điểm ảnh và hệ số từ bộ nhớ cục bộ, đưa một phép nhân vào `u_mul`, chờ hai chu kỳ rồi cộng tích vào thanh ghi tích lũy. Sau tap 8 lõi ghi giá trị tích lũy vào bộ nhớ đầu ra và chuyển sang cửa sổ kế tiếp.
4. Sau đầu ra cuối cùng lõi phát xung `o_finish`; BUSY xóa và DONE bật. CPU hỏi vòng CONV_STATUS cho tới khi DONE = 1.
5. CPU đặt OUT_ADDR = 0 và đọc N giá trị từ OUT_DATA (tự tăng), lưu vào vùng C trong DMEM; sau đó chạy bước so sánh và báo LED của Implementation A.

### 5.4 Bất biến

- BUSY và DONE không bao giờ cùng bằng 1 trong một chu kỳ.
- `u_mul.i_start` và lệnh ghi đầu ra chỉ xảy ra khi BUSY = 1; mỗi lần chạy hợp lệ có đúng 9N phép nhân và N lần ghi đầu ra.
- Tối đa một phép nhân đang thực hiện: lõi chỉ đưa phép nhân kế tiếp sau `o_done` của phép trước.
- `tap_q = 3 * kr_q + kc_q` và `pix_idx_q = base_q + kr_q * W + kc_q` trong mọi chu kỳ S_MUL / S_WAIT.
- CPU không bao giờ ghi được bộ nhớ ảnh, kernel hay đầu ra khi BUSY = 1 (lệnh ghi bị bỏ).

## 6. Giao diện ngoài và cổng

### 6.1 Danh mục giao diện

| Mã giao diện | Loại và phiên bản | Vai trò | Hướng tại biên IP | Miền clock | Bắt buộc / tùy chọn | Cấu hình |
|---|---|---|---|---|---|---|
| IF-001 | Clock và reset của `soc_top` | Nhận | Vào | CLK-SYS | Bắt buộc | Tất cả |
| IF-002 | Chân GPIO và LED của `soc_top` | Ngoại vi | Vào / ra | CLK-SYS | Bắt buộc | Tất cả |
| IF-003 | Đầu ra debug của `soc_top` | Quan sát | Ra | CLK-SYS | Bắt buộc | Tất cả |
| IF-004 | Slave MMIO CONV của `conv_mmio` (bus word single-cycle của project) | Slave nhóm 2 | Vào / ra | CLK-SYS | Bắt buộc | CFG-C |

### 6.2 Danh sách cổng đầy đủ

`soc_top` (không đổi so với Implementation A):

| Cổng | Hướng | Độ rộng | Ý nghĩa (chức năng) | Miền clock | Loại tín hiệu | Giá trị reset / rảnh | Timing / lấy mẫu | Cấu hình |
|---|---|---:|---|---|---|---|---|---|
| i_clk | Vào | 1 | Clock hệ thống của CPU, bộ nhớ, GPIO và CONV | CLK-SYS | clock | Chạy liên tục | Tích cực cạnh lên | Tất cả |
| i_rst_n | Vào | 1 | Reset hệ thống, tích cực mức thấp; `rst = ~i_rst_n` cấp cho GPIO và CONV | bất đồng bộ | reset (tích cực thấp, kích bất đồng bộ) | 0 trong lúc reset | Testbench nhả tại cạnh lên + 1 | Tất cả |
| i_gpio_pins | Vào | 32 | Chân vào GPIO, đọc qua MMIO nhóm 0 | CLK-SYS | data (hợp lệ khi CPU load) | 0 | Lấy mẫu khi đọc | Tất cả |
| o_led | Ra | 32 | Thanh ghi LED_OUT; bit 0 = PASS do chương trình C báo | CLK-SYS | level | 0 | Đổi sau một lệnh store của CPU | Tất cả |
| o_pc_debug | Ra | 32 | PC hiện tại (testbench dùng để phát hiện dừng) | CLK-SYS | data (hợp lệ mọi chu kỳ ngoài reset) | 0 | Đổi sau mỗi cạnh lên | Tất cả |
| o_insn_vld | Ra | 1 | Bằng 1 khi word đã nạp là lệnh RV32I được hỗ trợ | CLK-SYS | level | 1 | Tổ hợp | Tất cả |

`conv_mmio` (biên accelerator, instance `g_conv.u_conv`):

| Cổng | Hướng | Độ rộng | Ý nghĩa (chức năng) | Miền clock | Loại tín hiệu | Giá trị reset / rảnh | Timing / lấy mẫu | Cấu hình |
|---|---|---:|---|---|---|---|---|---|
| i_clk | Vào | 1 | Clock của thanh ghi, bộ nhớ và lõi | CLK-SYS | clock | Chạy liên tục | Tích cực cạnh lên | CFG-C |
| i_reset | Vào | 1 | Reset tích cực mức cao (`rst` của `soc_top`) | bất đồng bộ | reset (tích cực cao, bất đồng bộ) | 1 trong lúc reset | Xóa thanh ghi ngay lập tức | CFG-C |
| i_we | Vào | 1 | CPU store vào nhóm 2 | CLK-SYS | pulse (1 chu kỳ mỗi store) | 0 | Lệnh ghi có hiệu lực tại cạnh lên kết thúc chu kỳ | CFG-C |
| i_re | Vào | 1 | CPU load từ nhóm 2; điều kiện cho tác dụng phụ của OUT_DATA | CLK-SYS | pulse (1 chu kỳ mỗi load) | 0 | Con trỏ tăng tại cạnh lên kết thúc chu kỳ | CFG-C |
| i_off | Vào | 6 | Offset word `addr[7:2]` | CLK-SYS | data (hợp lệ cùng i_we hoặc i_re) | 0 | Giải mã tổ hợp | CFG-C |
| i_wdata | Vào | 32 | Dữ liệu store | CLK-SYS | data (hợp lệ cùng i_we) | 0 | Lấy mẫu tại cạnh lên | CFG-C |
| o_rdata | Ra | 32 | Dữ liệu đọc của thanh ghi được chọn | CLK-SYS | data (hợp lệ cùng i_re) | 0 | Tổ hợp theo `i_off` và trạng thái | CFG-C |
| o_hit | Ra | 1 | Bằng 1 khi `i_off` từ 0 đến 9 (bộ giải mã dùng cho cờ unmapped) | CLK-SYS | level | 1 với offset 0 | Tổ hợp | CFG-C |

### 6.3 Hành vi giao thức

Bus của project là bus dữ liệu single-cycle của Implementation A: mỗi lệnh một truy cập, không có chu kỳ chờ, dữ liệu đọc tổ hợp ngay trong chu kỳ, tác dụng của ghi và đọc xảy ra tại cạnh lên kết thúc chu kỳ. CONV chỉ nhận truy cập word; bộ giải mã đánh dấu truy cập MMIO nhỏ hơn word (`o_mmio_subword`) cho testbench.

| Trường hợp | Hành vi hợp lệ | Trường hợp không hợp lệ / không hỗ trợ | Phản hồi của IP | Mã yêu cầu |
|---|---|---|---|---|
| Store word vào offset 0..9 | Cập nhật thanh ghi / bộ nhớ theo mục 11.1 | Store vào IMG_DATA / KER_DATA khi BUSY | Bỏ qua, con trỏ không đổi | REQ-REG-005, REQ-ERR-001 |
| Load word từ offset 0..9 | Giá trị thanh ghi theo mục 11.1 | Load OUT_DATA khi BUSY | Trả 0, con trỏ không đổi | REQ-REG-007, REQ-ERR-001 |
| Offset 10..63 | Không có | Mọi truy cập | `o_hit = 0`, đọc ra 0, bỏ qua ghi | REQ-REG-001 |
| START | CTRL bit 0 = 1 khi BUSY = 0 | START khi BUSY | Bỏ qua | REQ-REG-002 |

### 6.4 Ngắt và sự kiện

| Tín hiệu/sự kiện | Cực tính | Điều kiện bật | Điều kiện xóa | Mặt nạ/ưu tiên | Vượt miền | Trạng thái reset |
|---|---|---|---|---|---|---|
| DONE (bit 1 của CONV_STATUS, hỏi vòng) | Tích cực cao | Lần chạy kết thúc (kích thước hợp lệ hoặc không) | START được chấp nhận kế tiếp hoặc reset | N/A: không có đường ngắt, CPU hỏi vòng | Không | 0 |

## 7. Clock, reset và nguồn

### 7.1 Miền clock

| Miền | Cổng clock | Cạnh | Dải tần số | Nguồn | Quan hệ với clock khác | Chính sách gating |
|---|---|---|---|---|---|---|
| CLK-SYS | i_clk | Lên | 50 MHz trong mô phỏng (chu kỳ 20 ns); tần số FPGA không thuộc milestone này | Testbench / dao động trên board | Chỉ một clock | Không gating |

### 7.2 CDC và RDC

| Mã vượt miền | Từ → tới | Tín hiệu | Cấu trúc | Xử lý reset | Ràng buộc / kiểm chứng |
|---|---|---|---|---|---|
| CDC-001 | Không có | N/A: SoC chỉ có một miền clock | Không | Một reset | Không áp dụng cho thiết kế này |

### 7.3 Miền reset và trình tự

| Mã reset | Cổng | Cực tính / kích | Đồng bộ hay bất đồng bộ | Phạm vi | Nhả reset | Giá trị reset |
|---|---|---|---|---|---|---|
| RST-SYS | i_rst_n (soc_top), i_reset = ~i_rst_n (conv_mmio) | Tích cực thấp ở soc_top, tích cực cao ở conv_mmio | Kích bất đồng bộ; môi trường nhả tại cạnh lên + 1 | CPU, GPIO, mọi thanh ghi CONV, BUSY/DONE, FSM, thanh ghi bộ nhân | Testbench nhả sau RESET_CYCLES cạnh clock | Thanh ghi về 0, FSM về S_IDLE; bộ nhớ không reset |

Bộ nhớ ảnh, kernel và đầu ra không có reset (REQ-RESET-001); nội dung chỉ hợp lệ sau khi CPU ghi (ảnh, kernel) hoặc sau DONE (đầu ra). Reset trong lúc đang chạy hủy lần chạy đó và không bật DONE.

### 7.4 Ý đồ nguồn (nếu có)

N/A: chỉ một miền nguồn luôn bật; SoC giảng dạy này không có retention hay isolation.

## 8. Tham số và cấu hình elaboration

Project giữ tên tham số của Implementation A (DEC-005); không áp dụng kiểu đặt tên `PARA_` của VLSIT.

| Tham số | Mục đích | Mặc định | Giá trị hợp lệ | Phụ thuộc / tổ hợp không hợp lệ | Tác dụng |
|---|---|---|---|---|---|
| ENABLE_MUL | Slot accelerator MUL (Implementation B) | 0 | Chỉ 0 | Giá trị khác dừng mô phỏng kèm lỗi | Buộc hằng `g_no_mul` |
| ENABLE_CONV | Slot accelerator CONV | 1 | 0 hoặc 1 | Giá trị khác dừng mô phỏng kèm lỗi | 1: `g_conv.u_conv`; 0: buộc hằng `g_no_conv` |
| IMEM_INIT_FILE | File `$readmemh` cho ROM lệnh | "imem.hex" | Đường dẫn file hoặc "" | Testbench truyền "" và nạp qua phân cấp | Ảnh chương trình |
| DMEM_INIT_FILE | File `$readmemh` cho RAM dữ liệu | "" | Đường dẫn file hoặc "" | Như trên | Ảnh dữ liệu |

| Cấu hình | Ghi đè tham số | Tính năng/giao diện | Phân cấp mong đợi | Đích elaboration/lint/tổng hợp |
|---|---|---|---|---|
| CFG-C | ENABLE_CONV = 1 | FEAT-001 đến FEAT-004 | `soc_top/g_conv/u_conv/{u_cs, u_core/u_mul}` | `make -C sim lint TOP=soc_top`; regression |
| CFG-A | ENABLE_CONV = 0 | Chỉ nền tảng | `soc_top/g_no_conv` | Elaboration |

## 9. Biểu diễn dữ liệu và số học

Mọi vector trong RTL đều không dấu; ý nghĩa có dấu được tạo bằng mở rộng dấu tường minh (không khai báo signed, REQ-RTL-001).

| Đại lượng | Độ rộng | Mã hóa / phạm vi | Mở rộng / cắt bớt | Tràn / hành vi không hợp lệ |
|---|---:|---|---|---|
| Điểm ảnh IMG | 8 | Không dấu 0..255 | Mở rộng không dấu lên 16 bit cho bộ nhân; đọc IMG_DATA mở rộng không dấu lên 32 | Bit 31:8 khi ghi bị bỏ qua |
| Hệ số K | 8 | Bù hai -128..127 | Mở rộng dấu lên 16 bit cho bộ nhân; đọc KER_DATA mở rộng dấu lên 32 | Bit 31:8 khi ghi bị bỏ qua |
| Tích | 32 | Bù hai, $-128 \cdot 255 \ldots 127 \cdot 255$ | Tích 16 x 16 chính xác | Không thể tràn |
| Tích lũy / đầu ra C | 32 | Bù hai, $|C| \le 9 \cdot 128 \cdot 255 = 293760$ | Không | Không thể tràn (cần 20 bit) |
| W, H | 32 | Hợp lệ 3..16 | Bit 4:0 được chốt tại START khi hợp lệ | Không hợp lệ → REQ-FUNC-006 |
| IMG_ADDR / KER_ADDR / OUT_ADDR | 32 | Hợp lệ khi nhỏ hơn 256 / 9 / 196 | Các bit thấp đánh chỉ số bộ nhớ | Ngoài phạm vi → truy cập bị bỏ / đọc 0 |
| CONV_STATUS | 32 | bit 0 BUSY, bit 1 DONE, bit 31:2 bằng 0 | Không | Không bao giờ bằng 0x3 |

**Bộ nhân (`mul_core`).** Với $b = -b_{15} 2^{15} + \sum_{i=0}^{14} b_i 2^i$, tích được tạo từ 16 tích riêng phần $pp_i = b_i \cdot (a_{ext} \ll i)$ ($a_{ext}$ là a mở rộng dấu lên 32 bit) và một cây cộng 4 tầng trong đó hàng cuối bị trừ: tầng 1 cộng từng cặp và tính $pp_{14} - pp_{15}$, tầng 2 đến 4 cộng các tổng. Phép tính theo modulo $2^{32}$, chính xác với 16 x 16. Tầng 1 ghi thanh ghi toán hạng khi có `i_start`, tầng 2 ghi thanh ghi tích; `o_done` phát xung hai chu kỳ sau `i_start`.

## 10. Hành vi chức năng chi tiết

### 10.1 Chế độ và chuyển trạng thái

`ctrl_status`: `o_start = i_ctrl_wr & i_ctrl_start & ~busy_q`; khi có `o_start` thì BUSY←1, DONE←0; khi có `i_finish` và BUSY = 1 thì BUSY←0, DONE←1.

FSM của `conv_core` (`state_q` 3 bit):

| Chế độ/trạng thái | Điều kiện vào | Hành vi | Điều kiện ra | Đầu ra / tác dụng phụ |
|---|---|---|---|---|
| S_IDLE | Reset, hoặc sau S_FINISH | Chờ START | START và kích thước hợp lệ → S_MUL (chốt W, H; xóa bộ đếm, base, chỉ số, tích lũy); START và kích thước không hợp lệ → S_FINISH | Không |
| S_MUL | Từ S_IDLE, từ S_WAIT (tap kế tiếp) hoặc từ S_WRITE (cửa sổ kế tiếp) | Điểm ảnh `img[pix_idx_q]` và hệ số `ker[tap_q]` được đọc tổ hợp và đưa vào bộ nhân | Luôn → S_WAIT | `u_mul.i_start = 1` |
| S_WAIT | Từ S_MUL | Chờ tích (2 chu kỳ) | Khi `o_done`: acc += tích; tap 8 → S_WRITE; ngược lại tap + 1, và kc + 1, pix_idx + 1 (kc ≠ 2) hoặc kc = 0, kr + 1, pix_idx + W − 2 (kc = 2) → S_MUL | Không |
| S_WRITE | Đã cộng xong tap 8 | Ghi acc vào `out_mem[out_idx_q]`; out_idx + 1; xóa acc, tap, kr, kc | Chưa phải cột cuối → S_MUL (col + 1, base + 1, pix_idx = base + 1); cột cuối nhưng chưa phải hàng cuối → S_MUL (col = 0, row + 1, base + 3, pix_idx = base + 3); đầu ra cuối → S_FINISH | `o_out_we = 1` |
| S_FINISH | Đã ghi đầu ra cuối hoặc kích thước không hợp lệ | Kết thúc trong một chu kỳ | Luôn → S_IDLE | `o_finish = 1` |

### 10.2 Các thao tác

| Mã thao tác | Đầu vào / điều kiện trước | Ngữ nghĩa xử lý | Kết quả / hoàn tất | Độ trễ / thứ tự |
|---|---|---|---|---|
| OP-001 START | Ghi CONV_CTRL, bit 0 = 1, BUSY = 0, W và H hợp lệ | Xung `o_start`; lõi rời S_IDLE | BUSY = 1 từ chu kỳ kế tiếp, DONE = 0 | Phép nhân đầu tiên được đưa vào 1 chu kỳ sau START |
| OP-002 PIXEL | Lõi đang chạy | Chín tap (S_MUL, S_WAIT, S_WAIT), rồi S_WRITE | Một giá trị đầu ra được ghi ở chỉ số $r(W-2)+c$ | 28 chu kỳ mỗi đầu ra, theo thứ tự hàng |
| OP-003 FINISH | Đã ghi đầu ra cuối | S_FINISH, `o_finish` | BUSY = 0, DONE = 1 | BUSY 28N + 1 chu kỳ; DONE tại START + 28N + 2 |
| OP-004 START với kích thước không hợp lệ | W hoặc H ngoài 3..16 | Không tính toán | DONE, bộ nhớ đầu ra không đổi | DONE tại START + 2 |
| OP-005 LOAD | Ghi IMG_DATA / KER_DATA | Lưu bit 7:0, con trỏ + 1 (BUSY = 0, trong phạm vi) | Bộ nhớ được cập nhật | Cùng chu kỳ (cạnh lên) |
| OP-006 READ | Load OUT_DATA | Trả đầu ra, con trỏ + 1 (BUSY = 0, trong phạm vi) | Giá trị đầu ra về CPU | Đọc tổ hợp, tăng con trỏ tại cạnh lên |
| OP-007 RESET | `i_reset` = 1 | Xóa bất đồng bộ thanh ghi, cờ, FSM | Trạng thái rảnh; bộ nhớ giữ nguyên | Tức thời |

### 10.3 Hành vi theo từng chu kỳ

**Kế hoạch dạng sóng (quy tắc R-024).** Người dùng giao toàn bộ quyết định thiết kế cho trợ lý ngày 2026-11-13; kế hoạch dưới đây (mỗi thao tác một hình, gồm trường hợp thành công và lỗi) được chọn theo sự ủy quyền đó. Mỗi dạng sóng bám theo RTL từng chu kỳ và cùng hành vi đó được TC_CONV_MMIO_001 và các test hệ thống kiểm tra. Mỗi cột là một chu kỳ clock; giá trị là giá trị được giữ trong chu kỳ đó. Hình 3 đến 9 được vẽ bằng WaveDrom 3.7.0; mỗi ô Hình hiển thị ảnh (nhấn vào ảnh để mở SVG kích thước đầy đủ) và các file nguồn WaveJSON được liệt kê dưới bảng.

| Mã dạng sóng | Chức năng / thao tác                         | Kịch bản (thành công / lỗi / biên) | Tín hiệu hiển thị                                                                                               | Hình                                 | Người dùng xác nhận                   |
| ------------ | -------------------------------------------- | ---------------------------------- | --------------------------------------------------------------------------------------------------------------- | ------------------------------------ | ------------------------------------- |
| WF-001       | OP-001 START và các tap đầu                  | Thành công                         | i_we, i_off, i_wdata[0], o_start, o_busy, o_done, state_q, tap_q, pix_idx_q, acc_q, u_mul.i_start, u_mul.o_done | [![Hình 3. WF-001 OP-001 START và các tap đầu](figures/wf001_start.svg)](figures/wf001_start.svg) | 2026-11-13 (quyết định được ủy quyền) |
| WF-002       | OP-002 ranh giới giữa hai điểm đầu ra        | Thành công                         | state_q, tap_q, col_q, pix_idx_q, acc_q, o_out_we, o_out_idx, o_out_data, u_mul.i_start, u_mul.o_done           | [![Hình 4. WF-002 OP-002 ranh giới giữa hai điểm đầu ra](figures/wf002_pixel.svg)](figures/wf002_pixel.svg) | 2026-11-13 (quyết định được ủy quyền) |
| WF-003       | OP-003 kết thúc và hỏi vòng DONE             | Thành công                         | state_q, tap_q, o_out_we, o_out_idx, o_finish, o_busy, o_done, i_re, i_off, o_rdata                             | [![Hình 5. WF-003 OP-003 kết thúc và hỏi vòng DONE](figures/wf003_finish.svg)](figures/wf003_finish.svg) | 2026-11-13 (quyết định được ủy quyền) |
| WF-004       | OP-004 START với kích thước không hợp lệ     | Lỗi                                | i_we, i_off, IMG_WIDTH, o_rdata, o_start, o_busy, o_done, state_q, o_finish, u_mul.i_start, o_out_we            | [![Hình 6. WF-004 OP-004 START với kích thước không hợp lệ](figures/wf004_invalid.svg)](figures/wf004_invalid.svg) | 2026-11-13 (quyết định được ủy quyền) |
| WF-005       | OP-005 nạp dữ liệu với tự tăng; ghi khi BUSY | Thành công và lỗi                  | i_we, i_re, i_off, i_wdata, o_rdata, img_wr, img_addr_q, busy                                                   | [![Hình 7. WF-005 OP-005 nạp dữ liệu với tự tăng; ghi khi BUSY](figures/wf005_load.svg)](figures/wf005_load.svg) | 2026-11-13 (quyết định được ủy quyền) |
| WF-006       | OP-006 đọc kết quả; đọc khi BUSY             | Thành công và lỗi                  | i_we, i_re, i_off, i_wdata, o_rdata, busy, done, out_addr_q                                                     | [![Hình 8. WF-006 OP-006 đọc kết quả; đọc khi BUSY](figures/wf006_readout.svg)](figures/wf006_readout.svg) | 2026-11-13 (quyết định được ủy quyền) |
| WF-007       | OP-007 reset trong lúc chạy                  | Biên                               | i_reset, o_busy, o_done, state_q, tap_q, acc_q, IMG_WIDTH, bộ nhớ                                               | [![Hình 9. WF-007 OP-007 reset trong lúc chạy](figures/wf007_reset.svg)](figures/wf007_reset.svg) | 2026-11-13 (quyết định được ủy quyền) |

Nguồn WaveDrom (WaveJSON): [WF-001](figures/wf001_start.json), [WF-002](figures/wf002_pixel.json), [WF-003](figures/wf003_finish.json), [WF-004](figures/wf004_invalid.json), [WF-005](figures/wf005_load.json), [WF-006](figures/wf006_readout.json), [WF-007](figures/wf007_reset.json).

Bảng chu kỳ của một tap (t0 = chu kỳ S_MUL):

| Chu kỳ / sự kiện | Điều kiện vào | Trạng thái/hành động | Điều kiện ra |
|---|---|---|---|
| t0 | Đọc điểm ảnh và hệ số tại `pix_idx_q`, `tap_q` | S_MUL; bộ nhân ghi toán hạng vào thanh ghi ở cuối t0 | `u_mul.i_start = 1` |
| t1 | Không | S_WAIT; bộ nhân tạo tích | `u_mul.o_done = 0` |
| t2 | `u_mul.o_done = 1` | S_WAIT; acc += tích, các chỉ số tiến lên ở cuối t2 | S_MUL kế tiếp tại t3, hoặc S_WRITE sau tap 8 |

### 10.4 Phân xử, đệm và thông lượng

Chỉ có một master (CPU) nên không cần phân xử. CPU không truy cập được bộ nhớ khi BUSY (ghi bị bỏ, đọc OUT_DATA trả 0), nên trong lúc chạy lõi toàn quyền với bộ nhớ. Lõi chỉ có một phép nhân đang thực hiện: khoảng khởi tạo 3 chu kỳ mỗi tap, 28 chu kỳ mỗi đầu ra, 28N + 1 chu kỳ BUSY mỗi lần chạy. Riêng bộ nhân có thể nhận một phép nhân mỗi chu kỳ; bộ điều khiển vòng lặp cố ý tuần tự hóa (DEC-002), đánh đổi tốc độ để có một bộ nhân và bộ điều khiển đơn giản.

### 10.5 Bộ nhớ và lưu trữ

| Mã lưu trữ | Loại | Độ sâu × độ rộng | Cổng | Độ trễ đọc | Mặt nạ ghi | Reset/khởi tạo | ECC/parity | Hiện thực |
|---|---|---|---|---|---|---|---|---|
| MEM-001 img_mem | Mảng thanh ghi | 256 × 8 | 1 ghi (CPU), 2 đọc tổ hợp (lõi, CPU) | 0 chu kỳ | Không | Không reset | Không | Flip-flop / LUT RAM suy ra |
| MEM-002 ker_mem | Mảng thanh ghi | 9 × 8 | 1 ghi (CPU), 2 đọc tổ hợp | 0 chu kỳ | Không | Không reset | Không | Flip-flop suy ra |
| MEM-003 out_mem | Mảng thanh ghi | 196 × 32 | 1 ghi (lõi), 1 đọc tổ hợp (CPU) | 0 chu kỳ | Không | Không reset | Không | Flip-flop / LUT RAM suy ra |

Các bên ghi không bao giờ đụng nhau: CPU chỉ ghi MEM-001/MEM-002 khi BUSY = 0, lõi chỉ ghi MEM-003 khi BUSY = 1. Chỉ số ngoài độ sâu không bao giờ được ghi; CPU đọc với con trỏ ngoài phạm vi nhận 0.

## 11. Thanh ghi và mô hình lập trình

### 11.1 Nguồn đặc tả CSR

Bản đồ thanh ghi được định nghĩa ngay tại đây, không dùng workbook CSR của VLSIT (DEC-001): bản đồ do REF-001 cố định, bus là bus MMIO của project (không phải APB) và tệp thanh ghi được viết tay bên trong `conv_mmio`. Địa chỉ gốc `0x4000_0200` (MMIO nhóm 2), offset word `i_off = addr[7:2]`.

| Mục | Đặc tả |
|---|---|
| File workbook CSR | Không có (DEC-001) |
| Sheet dùng cho IP này | N/A: không có workbook, bản đồ ở dưới |
| Phiên bản / ngày workbook | N/A: bản đồ phiên bản 1.0 của tài liệu này, 2026-11-13 |
| Bộ sinh CSR | N/A: viết tay trong `conv_mmio.v` vì bus không phải APB |
| Tên module CSR | `conv_mmio` |
| Tiền tố thanh ghi | Tên `CONV_` / `IMG_` / `KER_` / `OUT_` theo REF-001 |
| Bất đồng bộ | 0: một clock `i_clk` |
| Clock APB và clock thanh ghi | N/A: không có APB; CLK-SYS |
| Nguồn của `i_protect_en` và `i_slverr_en` | N/A: bus này không có phản hồi lỗi kiểu APB |

| Offset | Địa chỉ | Tên | Truy cập | Reset | Mô tả |
|---:|---|---|---|---|---|
| 0x00 | 0x4000_0200 | CONV_CTRL | W (đọc ra 0) | 0 | bit 0 START: 1 khởi động một lần chạy khi BUSY = 0; các bit khác bị bỏ qua |
| 0x04 | 0x4000_0204 | CONV_STATUS | R | 0 | bit 0 BUSY, bit 1 DONE, bit 31:2 bằng 0 |
| 0x08 | 0x4000_0208 | IMG_WIDTH | RW | 0 | W, lưu đủ 32 bit; hợp lệ 3..16 |
| 0x0C | 0x4000_020C | IMG_HEIGHT | RW | 0 | H, lưu đủ 32 bit; hợp lệ 3..16 |
| 0x10 | 0x4000_0210 | IMG_ADDR | RW | 0 | Con trỏ ảnh; + 1 khi ghi IMG_DATA có hiệu lực |
| 0x14 | 0x4000_0214 | IMG_DATA | RW | N/A: bộ nhớ, không reset | Ghi: điểm ảnh bit 7:0 vào `img_mem[IMG_ADDR]`; đọc: điểm ảnh mở rộng không dấu |
| 0x18 | 0x4000_0218 | KER_ADDR | RW | 0 | Con trỏ kernel; + 1 khi ghi KER_DATA có hiệu lực |
| 0x1C | 0x4000_021C | KER_DATA | RW | N/A: bộ nhớ, không reset | Ghi: hệ số bit 7:0 vào `ker_mem[KER_ADDR]`; đọc: mở rộng dấu |
| 0x20 | 0x4000_0220 | OUT_ADDR | RW | 0 | Con trỏ đầu ra; + 1 khi đọc OUT_DATA có hiệu lực |
| 0x24 | 0x4000_0224 | OUT_DATA | R | N/A: bộ nhớ, không reset | `out_mem[OUT_ADDR]`; bằng 0 khi BUSY hoặc ngoài phạm vi |
| 0x28..0xFC | 0x4000_0228.. | không có | không có | không có | `o_hit = 0`; đọc ra 0, bỏ qua ghi |

### 11.2 Trình tự phần mềm

Chương trình C (`software/impl_c.S`, 59 lệnh) dùng bố trí DMEM của Implementation A: H tại 0x000, W tại 0x004, trạng thái tại 0x008 (testbench ghi PASS = 1, chương trình ghi FAIL = 0), IMG tại 0x010 (1 byte mỗi điểm ảnh), K tại 0x110 (9 byte có dấu), C tại 0x120 (word), GOLDEN tại 0x430 (word), đỉnh stack 0x1000.

```mermaid
flowchart TD
    S01["S01 [M] LED_OUT = 0, doc H va W tu DMEM"] --> S02["S02 [M] ghi IMG_WIDTH, IMG_HEIGHT"]
    S02 --> S03["S03 [M] IMG_ADDR = 0; W*H lenh store vao IMG_DATA"]
    S03 --> S04["S04 [M] KER_ADDR = 0; 9 lenh store vao KER_DATA"]
    S04 --> S05["S05 [M] CONV_CTRL.START = 1"]
    S05 --> S06{"S06 [M] CONV_STATUS.DONE = 1 ?"}
    S06 -- chua --> S06
    S06 -- roi --> S07["S07 [M] OUT_ADDR = 0; N lenh load OUT_DATA luu vao C"]
    S07 --> S08{"S08 [M] C[i] = GOLDEN[i] voi moi i ?"}
    S08 -- "sai lech dau tien" --> S09["S09 [O] status = FAIL (chi khi co sai lech)"]
    S08 -- "tat ca bang nhau" --> S10["S10 [M] LED_OUT = status, dung"]
    S09 --> S10
```

| STT | Bước | Tùy chọn (M/O) | Giao diện | CSR | Mô tả |
|---|---|---|---|---|---|
| S01 | LED_OUT = 0, đọc H và W | M | CPU store vào GPIO, load từ DMEM | N/A: GPIO và DMEM, không phải thanh ghi CONV | Xóa LED kết quả và lấy kích thước ảnh |
| S02 | Ghi W và H | M | CPU store vào MMIO nhóm 2 | IMG_WIDTH = W, IMG_HEIGHT = H | Cấu hình lần chạy; được chốt tại START |
| S03 | Nạp ảnh | M | CPU `lbu` từ DMEM, store vào MMIO | IMG_ADDR = 0, rồi IMG_DATA × W*H | Điền `img_mem` theo hàng với con trỏ tự tăng |
| S04 | Nạp kernel | M | CPU `lb` từ DMEM, store vào MMIO | KER_ADDR = 0, rồi KER_DATA × 9 | Điền `ker_mem` với con trỏ tự tăng |
| S05 | Khởi động | M | CPU store | CONV_CTRL = 1 (START) | Khởi động lõi điều khiển vòng lặp |
| S06 | Hỏi vòng DONE | M | CPU load | Hỏi CONV_STATUS tới khi bit 1 (DONE) = 1 | Chờ 28N + 2 chu kỳ tính toán |
| S07 | Đọc kết quả | M | CPU load từ MMIO, store vào DMEM | OUT_ADDR = 0, rồi OUT_DATA × N | Chép C vào 0x120 với con trỏ tự tăng |
| S08 | So sánh | M | CPU load từ DMEM | N/A: chỉ DMEM | Cùng vòng so sánh với Implementation A |
| S09 | Báo FAIL | O | CPU store vào DMEM | N/A: word trạng thái trong DMEM | Chỉ thực hiện ở sai lệch đầu tiên |
| S10 | Báo kết quả và dừng | M | CPU store vào GPIO | N/A: LED_OUT của GPIO | LED_OUT[0] = 1 khi PASS; `jal x0, halt` |

Số truy cập CONV không tính hỏi vòng: 3 (W, H, IMG_ADDR) + W*H + 1 (KER_ADDR) + 9 + 1 (START) + 1 (OUT_ADDR) + N.

### 11.3 Kết nối CSR với thiết kế

| Thanh ghi.trường | Hướng tại CSR | Tín hiệu thiết kế | Miền clock của tín hiệu | Ghi chú hành vi |
|---|---|---|---|---|
| CONV_CTRL.START | Điều khiển ra | `u_cs.i_ctrl_wr`, `i_ctrl_start` → `o_start` | CLK-SYS | Xung tổ hợp một chu kỳ trong chu kỳ store |
| CONV_STATUS.BUSY, DONE | Trạng thái vào | `u_cs.o_status` | CLK-SYS | Chỉ phần cứng bật và xóa |
| IMG_WIDTH, IMG_HEIGHT | Điều khiển ra | `u_core.i_width`, `i_height` | CLK-SYS | Lõi chốt tại START |
| IMG_ADDR / IMG_DATA | Phần cứng nạp (tăng) | `img_wr`, `img_mem` | CLK-SYS | Phần mềm ghi IMG_ADDR được ưu tiên hơn việc tự tăng (không thể trùng: mỗi chu kỳ một truy cập) |
| KER_ADDR / KER_DATA | Phần cứng nạp (tăng) | `ker_wr`, `ker_mem` | CLK-SYS | Giống ảnh |
| OUT_ADDR / OUT_DATA | Phần cứng nạp (tăng) | `out_rd`, `out_mem` | CLK-SYS | Việc tăng có điều kiện `i_re` |

### 11.4 Hành vi truy cập APB của CSR

N/A: thanh ghi CONV không nằm trên APB (DEC-001); hành vi của bus project như sau:

| Trường hợp | Hành vi |
|---|---|
| Đọc hoặc ghi bình thường | Hoàn tất trong cùng chu kỳ, không có chu kỳ chờ |
| Ghi với PSTRB không phải toàn 1 | N/A: cổng CONV không có strobe; bộ giải mã đánh dấu truy cập MMIO nhỏ hơn word cho testbench |
| Địa chỉ không thẳng hàng word | Bỏ qua `addr[1:0]`; bộ giải mã đánh dấu truy cập nhỏ hơn word |
| Địa chỉ thẳng hàng nhưng không phải thanh ghi | `o_hit = 0`; đọc 0; bỏ qua ghi |
| Truy cập non-secure (PPROT[1] = 1) | N/A: bus không có tín hiệu bảo vệ |
| Bit dự trữ | Đọc 0; các bit ghi ngoài trường bị bỏ qua |
| Reset | Thanh ghi về 0 ngay (bất đồng bộ); bộ nhớ giữ nội dung |

## 12. Xử lý lỗi và phục hồi

| Mã lỗi | Điều kiện phát hiện | Phản hồi / trạng thái quan sát được | Ngắt | Xóa/phục hồi | Hành vi reset |
|---|---|---|---|---|---|
| ERR-001 | START với W hoặc H ngoài 3..16 | Không tính toán; BUSY 1 chu kỳ, rồi DONE | Không | Ghi kích thước hợp lệ và START lại | Được xóa |
| ERR-002 | Ghi IMG_DATA / KER_DATA khi BUSY | Lệnh ghi bị bỏ, con trỏ không đổi | Không | Ghi lại sau DONE | Được xóa |
| ERR-003 | Đọc OUT_DATA khi BUSY | Trả 0, con trỏ không đổi | Không | Đọc sau DONE | Được xóa |
| ERR-004 | Con trỏ ngoài phạm vi (IMG ≥ 256, KER ≥ 9, OUT ≥ 196) | Ghi bị bỏ / đọc 0, không tăng | Không | Ghi lại con trỏ | Con trỏ về 0 |
| ERR-005 | START khi BUSY | Bị bỏ qua; lần chạy tiếp tục | Không | Không cần | Được xóa |
| ERR-006 | Offset 10..63 | `o_hit = 0`, đọc 0, bỏ qua ghi; bộ giải mã bật `o_unmapped` | Không | Không | Không |

Không có bit trạng thái lỗi; phần mềm nhận ra ERR-001 vì DONE lên sau 2 chu kỳ và bộ nhớ đầu ra không đổi.

## 13. Hiệu năng, công suất và diện tích

Đo bằng mô phỏng (QuestaSim 2021.2, clock 20 ns), seed 20261109, bởi `tb_soc_top_acc`; số chu kỳ của Implementation A lấy từ log của `riscv_soc_software_only` với cùng dữ liệu và cùng cách phát hiện dừng.

| Mã chỉ số | Chỉ số | Mục tiêu / giới hạn | Điều kiện | Cách đo | Cứng / mục tiêu |
|---|---|---|---|---|---|
| PPA-001 | Tần số tối đa | Chưa đo: tổng hợp nằm ngoài milestone này (OPEN-003) | Không | STA sau tổng hợp | Mục tiêu |
| PPA-002 | Diện tích | Chưa đo (OPEN-003); cấu trúc: 1 bộ nhân (16 tích riêng phần, 15 bộ cộng), 1 thanh ghi tích lũy, 3 bộ nhớ nhỏ | Không | Báo cáo tổng hợp | Mục tiêu |
| PPA-003 | Công suất động/rò | Chưa đo (OPEN-003) | Không | Phân tích công suất | Mục tiêu |
| PERF-001 | Độ trễ tính toán START → DONE | 28N + 2: 1010 chu kỳ (8 x 8), 5490 (16 x 16); đo được bằng đúng giá trị này | CFG-C | Kiểm tra trong TC_SOC_TOP_001/002 | Cứng |
| PERF-002 | Số truy cập CPU ↔ accelerator | 115 (8 x 8), 467 (16 x 16) không tính hỏi vòng; tính cả hỏi vòng là 453 và 2298 | Chương trình C | Monitor bus | Cứng |
| PERF-003 | Số chu kỳ từ nhả reset tới dừng | A: 19582 / 105342; C: 1885 / 9292; tăng tốc 10,4x / 11,3x | 8 x 8 / 16 x 16 | Phát hiện dừng trong cả hai testbench | Mục tiêu |
| PERF-004 | Cửa sổ accelerator, từ truy cập CONV đầu tới cuối | 1610 (8 x 8), 7897 (16 x 16) chu kỳ | Chương trình C | Monitor bus | Mục tiêu |
| PERF-005 | Số bộ nhân phần cứng | 1 ở C (0 ở A) | CFG-C | Kiểm tra mã, đếm 9N = 324 / 1764 phép nhân | Cứng |

## 14. Hợp đồng hiện thực RTL

### 14.1 Nền tảng code bắt buộc

Các module mới theo phong cách code của RTL Implementation A được dùng lại và quy tắc của project (DEC-005): Verilog-2005, mỗi file `.v` một module trùng tên, cổng kiểu ANSI với tiền tố `i_` / `o_`, vector `wire` / `reg` không có `signed`, không dùng toán tử `*`, `always @(posedge i_clk or posedge i_reset)` cho trạng thái với reset bất đồng bộ tích cực cao, gán liên tục cho logic tổ hợp, `default` tường minh trong mọi `case`, nối cổng theo tên, mã hóa trạng thái bằng `localparam`, có chú thích đầu file nêu chức năng và tham chiếu đặc tả, thụt lề 2 dấu cách và chú thích tiếng Anh. Bộ nhớ là mảng thanh ghi không reset, viết trong khối `always @(posedge i_clk)` riêng. RTL mới không có code chỉ dành cho mô phỏng; phần kiểm tra tham số của `soc_top` nằm trong `translate_off`.

### 14.2 Phân cấp RTL

| Module | Trách nhiệm | Cha / instance | Miền clock/reset | Giao diện |
|---|---|---|---|---|
| soc_top (`rtl/soc_top.v`) | Top SoC dạng cấu trúc, slot CONV qua generate | Top | CLK-SYS, RST-SYS | Mục 6.2 |
| conv_mmio (`rtl/conv_mmio.v`) | Thanh ghi, bộ nhớ, bộ chọn dữ liệu đọc | `soc_top/g_conv/u_conv` | CLK-SYS, `i_reset` | IF-004 |
| ctrl_status (`rtl/ctrl_status.v`) | START / BUSY / DONE | `u_conv/u_cs` | CLK-SYS, `i_reset` | `i_ctrl_wr`, `i_ctrl_start`, `i_finish`, `o_start`, `o_busy`, `o_done`, `o_status` |
| conv_core (`rtl/conv_core.v`) | FSMD điều khiển vòng lặp | `u_conv/u_core` | CLK-SYS, `i_reset` | `i_start`, `i_width`, `i_height`, cổng bộ nhớ, `o_out_*`, `o_finish` |
| mul_core (`rtl/mul_core.v`) | Bộ nhân duy nhất | `u_core/u_mul` | CLK-SYS, `i_reset` | `i_start`, `i_a[15:0]`, `i_b[15:0]`, `o_done`, `o_result[31:0]` |
| single_cycle, imem, dmem, mmio_decoder, gpio_led và các module con | Nền tảng dùng lại (không đổi) | `soc_top/u_cpu`, `u_imem`, `u_dmem`, `u_dec`, `u_gpio` | CLK-SYS | REF-004 |

### 14.3 Giả định tổng hợp

| Mục | Giá trị / nguồn |
|---|---|
| Top / danh sách file nguồn | `soc_top`, `sim/rtl.f` |
| Phiên bản và tùy chọn frontend | QuestaSim 2021.2 `vlog -lint` + `vopt` (`make -C sim lint TOP=soc_top`); Verilator `--lint-only -Wall` làm lần kiểm tra thứ hai |
| Tham số/cấu hình | CFG-C (ENABLE_CONV = 1) |
| Thư viện/corner | N/A: milestone này không tổng hợp (OPEN-003) |
| Luồng bộ nhớ | Mảng thanh ghi suy ra; `rtl/dmem.v` là DMEM cho mô phỏng, `rtl/fpga/dmem.v` là biến thể FPGA của Implementation A |
| Cấu hình luật lint | Lint mặc định của QuestaSim: 0 lỗi, 0 cảnh báo; Verilator: chỉ còn cảnh báo PINCONNECTEMPTY ở đầu ra không dùng của code dùng lại |

## 15. Đặc tả kiểm chứng

### 15.1 Phạm vi và chiến lược

Hai testbench tự kiểm chạy trong môi trường QuestaSim dùng chung `sim/` (`make -C sim all TESTNAME=TC_ID`, `./run.csh`, `./report.csh`; danh sách regression `sim/pat.list`):

- **Mức hệ thống** `tb_soc_top` (dùng lại từ Implementation A, `ENABLE_CONV = 1`, chương trình C): mô hình chuẩn `tb_soc_top_model` tính lại C từ IMG và K của ảnh DMEM được nạp; bộ kiểm tra so sánh mọi phép so sánh của CPU, toàn bộ vùng C trong bản dump DMEM và `o_led`. Thành phần thêm vào `tb_soc_top_acc` quan sát các tên phân cấp của REF-003 (`g_conv.u_conv.u_cs`, `u_core`, `u_core.u_mul`) và kiểm tra REQ-FUNC-003, REQ-FUNC-005, REQ-PERF-001 và REQ-PERF-002 với giá trị công thức tính từ H và W.
- **Mức khối** `tb_conv_mmio` (driver, monitor, model, checker, logger): mỗi chu kỳ `o_rdata` và `o_hit` được so với mô hình đặc tả `tb_conv_mmio_model`, nên giá trị thanh ghi, tự tăng và timing BUSY/DONE được kiểm tra từng chu kỳ.

Dữ liệu: `sim/script/soc_top_gen_vectors.py` (seed 20261109) dịch chương trình C và ghi `doc/database/input/TC_ID/dmem.hex` và `vectors.txt`; TC_SOC_TOP_001/002 giống từng bit với Implementation A (REQ-INT-002).

### 15.2 Kế hoạch test theo yêu cầu

| Mã test | Yêu cầu | Kịch bản / kích thích | Kết quả mong đợi | Loại test | Cấu hình |
|---|---|---|---|---|---|
| TEST-001 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-005, REQ-PERF-001, REQ-PERF-002, REQ-PERF-003, REQ-INT-001, REQ-INT-002, REQ-IF-001, REQ-VER-001 | TC_SOC_TOP_001: chương trình C, ảnh ngẫu nhiên 8 x 8, kernel ngẫu nhiên (cùng dmem.hex với A) | 36 giá trị C và LED = 1 khớp mô hình; 324 phép nhân, 36 lần ghi, BUSY 1009, độ trễ 1010, 115 truy cập | Định hướng với dữ liệu ngẫu nhiên | CFG-C |
| TEST-002 | Như TEST-001 | TC_SOC_TOP_002: ảnh ngẫu nhiên 16 x 16, kernel ngẫu nhiên (cùng dmem.hex với A) | 196 giá trị C, LED = 1; 1764 phép nhân, 196 lần ghi, BUSY 5489, độ trễ 5490, 467 truy cập | Định hướng với dữ liệu ngẫu nhiên | CFG-C |
| TEST-003 | REQ-FUNC-001, REQ-FUNC-002, REQ-VER-001, REQ-PERF-001, REQ-PERF-002 | TC_SOC_TOP_003: ảnh ngẫu nhiên 16 x 16, kernel Laplacian [[-1,-1,-1],[-1,8,-1],[-1,-1,-1]] (kernel thứ ba) | Như TEST-002 | Định hướng | CFG-C |
| TEST-004 | REQ-REG-001 đến REQ-REG-007, REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-006, REQ-ERR-001, REQ-RESET-001, REQ-PERF-001 | TC_CONV_MMIO_001: giá trị reset và giải mã; truy cập thanh ghi 32 bit; nạp, đọc lại và luật phạm vi; chạy 3 x 3 (N = 1); chạy 5 x 4 kèm truy cập và START khi BUSY rồi khởi động lại; kích thước sai W = 2, H = 17, W = 0x10005; chạy 16 x 16 với mọi điểm ảnh 255 và kernel toàn -128 và toàn 127; reset trong lúc chạy | Mọi lần đọc và mọi chu kỳ rảnh bằng mô hình (466 lần kiểm) | Định hướng | CFG-C |
| TEST-005 | REQ-RTL-001, REQ-IF-001 | `make -C sim lint TOP=soc_top`; lint Verilator; kiểm tra mã tìm `*` và `signed` | 0 lỗi, 0 cảnh báo | Lint / kiểm tra mã | CFG-C |
| TEST-006 | REQ-FUNC-003, REQ-FUNC-004, REQ-REG-007, REQ-ERR-001, REQ-FUNC-006 | Phân tích đột biến (mutation) trên bản sao tạm: bước chỉ số hàng kernel, hàng dấu của bộ nhân, ghi dữ liệu khi BUSY, đọc OUT_DATA khi BUSY, kiểm tra kích thước chỉ trên 5 bit, điều kiện chặn START | Mọi đột biến đều bị phát hiện, trừ điều kiện chặn START tương đương chức năng | Phân tích | CFG-C |

### 15.3 Assertion và coverage

| Mã property / coverage | Mục đích | Yêu cầu | Bộ kiểm / nguồn | Tiêu chí chấp nhận |
|---|---|---|---|---|
| COV-001 | Code coverage của accelerator (statement, branch, condition, expression, FSM) gộp trên toàn regression | REQ-FUNC-004, REQ-VER-001 | `./run.csh cov`, `sim/coverage/summary_report.txt` | Đo được: statement 98,4 đến 100 %, branch 95,2 đến 100 %, trạng thái FSM 5/5; phần thiếu là không thể chạm tới (`default` của FSM, `i_finish` khi BUSY = 0, chỉ số kernel ≥ 9 khi lõi đọc) |
| SVA-001 | BUSY và DONE không bao giờ cùng bằng 1; bộ nhân và lệnh ghi đầu ra chỉ hoạt động khi BUSY | REQ-REG-003, REQ-FUNC-003 | Kiểm tra thủ tục trong `tb_soc_top_acc` (Verilog-2005, không dùng SVA) | Không có PROTOCOL ERROR trong mọi test |

Chính sách X: so sánh dùng `===` / `!==`; đọc ra X là FAIL. Các test không bao giờ đọc một ô nhớ chưa được ghi.

### 15.4 Formal, CDC và RDC

| Phân tích | Phạm vi | Giả định / ràng buộc | Cách đánh giá |
|---|---|---|---|
| Formal | Không chạy: luồng môn học không có công cụ formal | Không | Dùng coverage mô phỏng thay thế (COV-001) |
| CDC / RDC | N/A: một clock và một reset | Không | Kiểm tra mã |

## 16. DFT và khả năng kiểm tra

| Chủ đề | Yêu cầu / quyết định |
|---|---|
| Kiến trúc scan và phạm vi scan | N/A: đích FPGA/giảng dạy, không chèn scan |
| Clock, điều khiển, reset khi test | N/A: không có chế độ test; reset bất đồng bộ tới mọi flip-flop của RTL mới trừ bộ nhớ |
| Vào/ra chế độ test và trạng thái an toàn | N/A: không có chế độ test |
| MBIST, sửa bộ nhớ, LBIST | N/A: bộ nhớ là mảng thanh ghi, quan sát được qua thanh ghi MMIO |
| Truy cập test, wrapper, điểm test | Mọi trạng thái của accelerator đọc được qua CONV_STATUS, các con trỏ và thanh ghi dữ liệu |
| Test enable cho clock gating | N/A: không có clock gating |
| Ràng buộc và loại trừ ATPG | N/A: milestone này không có ATPG |
| Kiến trúc chèn DFT và sản phẩm test sinh ra | N/A: REF-001 không yêu cầu |

## 17. Thiết kế vật lý và tích hợp timing

### 17.1 Ràng buộc và ngân sách timing

N/A: milestone này không bàn giao; sản phẩm là RTL đã mô phỏng; hiện thực FPGA và STA là mục mở OPEN-003. Các ràng buộc dưới đây mô tả thiết lập một clock dự kiến.

#### 17.1.1 Clock và kịch bản phân tích

| Mã clock | Cổng / đối tượng nguồn | Chính/sinh và master | Chu kỳ, dạng sóng, pha / tỉ lệ | Latency / uncertainty / transition | Nhóm clock / chế độ | Nguồn ràng buộc |
|---|---|---|---|---|---|---|
| CLK-SYS | `i_clk` của `soc_top` | Chính | 20 ns (50 MHz), duty 50 % | Chưa đặc tả: chưa có luồng hiện thực (OPEN-003) | Một nhóm | Chưa bàn giao (OPEN-003) |

#### 17.1.2 Ngân sách timing giao diện

| Giao diện / nhóm cổng | Hướng | Clock tham chiếu | Delay ngoài min / max | Transition vào / tải ra | Ngân sách timing của IP | Chế độ / điều kiện | Nguồn ràng buộc |
|---|---|---|---|---|---|---|---|
| `i_gpio_pins`, `o_led` | Vào / ra | CLK-SYS | Chưa đặc tả: mức board, ngoài milestone này | Chưa đặc tả | Chưa đặc tả | Tất cả | Chưa bàn giao (OPEN-003) |

Đường găng dự kiến nằm trong CPU single-cycle (nạp lệnh, giải mã, ALU, bus dữ liệu, mux đọc); bên trong accelerator, đường dài nhất là cây cộng 4 tầng của `mul_core` (có thanh ghi ở cả hai phía) và đường đọc bộ nhớ tổ hợp vào thanh ghi toán hạng của bộ nhân.

#### 17.1.3 Danh mục ngoại lệ timing

| Mã ngoại lệ | Loại / lệnh SDC | Từ | Qua | Tới | Giá trị và ý nghĩa setup/hold/min/max | Chế độ / điều kiện | Lý do kỹ thuật |
|---|---|---|---|---|---|---|---|
| EXC-001 | Không có | Không | Không | Không | Không có ngoại lệ | Tất cả | Một miền clock đồng bộ; không giả định đường multicycle dù kết quả bộ nhân được dùng hai chu kỳ sau toán hạng |

### 17.2 Giả định vật lý

| Chủ đề | Yêu cầu / giả định |
|---|---|
| Macro cứng/bộ nhớ và view | Không có; bộ nhớ được suy ra |
| Floorplan, vùng đặt, vị trí chân | N/A: RTL mềm |
| Mục tiêu mật độ/nghẽn | N/A: RTL mềm |
| Ý đồ nguồn, cây clock/reset | Một clock, một reset |
| Tín hiệu fanout cao, cell chỉ vật lý | `rst` tỏa tới mọi thanh ghi của accelerator |
| Cell ECO/dự phòng | N/A: RTL mềm |
| Corner trích xuất và phân tích timing | N/A: chưa hiện thực (OPEN-003) |
| Dạng bàn giao: RTL/netlist/layout cứng | RTL |

## 18. Bảo mật, an toàn và độ tin cậy

| Chủ đề | Yêu cầu / lý do | Cách kiểm chứng / hành vi mong đợi |
|---|---|---|
| Biên bảo mật và giả định mối đe dọa | N/A: một chương trình bare-metal trên SoC giảng dạy | Không |
| Kiểm soát truy cập / đặc quyền | N/A: không có mức đặc quyền | Không |
| Xóa an toàn / zeroization | N/A: theo thiết kế bộ nhớ giữ dữ liệu qua reset (REQ-RESET-001) | Nhánh reset của TEST-004 |
| Rò rỉ thông tin / kênh kề | N/A: không xử lý bí mật | Không |
| ECC/parity và phát hiện lỗi | N/A: REF-001 không yêu cầu | Không |
| Mục tiêu an toàn / mức toàn vẹn | N/A: không có chức năng an toàn | Không |
| Chẩn đoán, trạng thái an toàn khi lỗi, phục hồi | Phản hồi xác định cho kích thước sai và truy cập sai (mục 12); reset đưa về trạng thái rảnh | TEST-004 |

## 19. Truy vết yêu cầu tới kiểm chứng

| Mã yêu cầu | Module/vị trí RTL | Test/property | Phương pháp kiểm chứng / phân tích | Cấu hình |
|---|---|---|---|---|
| REQ-FUNC-001 | conv_core (tích lũy trong S_WAIT), mul_core | TEST-001, TEST-002, TEST-003, TEST-004 | Mô phỏng so với mô hình chuẩn | CFG-C |
| REQ-FUNC-002 | conv_core (dims_ok, last_col, last_row) | TEST-001, TEST-002, TEST-004 | Mô phỏng (3 x 3, 5 x 4, 8 x 8, 16 x 16) | CFG-C |
| REQ-FUNC-003 | conv_core u_mul | TEST-001, TEST-002, TEST-006, SVA-001 | Đếm 9N phép nhân, kiểm tra mã, đột biến | CFG-C |
| REQ-FUNC-004 | conv_core | TEST-006, COV-001 | Kiểm tra mã, coverage FSM, đột biến | CFG-C |
| REQ-FUNC-005 | conv_core S_WRITE | TEST-001, TEST-002 | Đếm N lần ghi và dump DMEM | CFG-C |
| REQ-FUNC-006 | conv_core S_IDLE, S_FINISH | TEST-004, TEST-006 | Mô phỏng, đột biến | CFG-C |
| REQ-REG-001 | conv_mmio o_hit, o_rdata | TEST-004 | Mô phỏng | CFG-C |
| REQ-REG-002 | ctrl_status | TEST-004 | Mô phỏng | CFG-C |
| REQ-REG-003 | ctrl_status | TEST-004, SVA-001 | Theo dõi STATUS mỗi chu kỳ | CFG-C |
| REQ-REG-004 | Thanh ghi conv_mmio | TEST-004 | Mô phỏng | CFG-C |
| REQ-REG-005 | conv_mmio img_wr, ker_wr | TEST-004 | Mô phỏng | CFG-C |
| REQ-REG-006 | Mux đọc conv_mmio | TEST-004 | Mô phỏng | CFG-C |
| REQ-REG-007 | conv_mmio out_rd | TEST-004, TEST-006 | Mô phỏng, đột biến | CFG-C |
| REQ-ERR-001 | Điều kiện busy trong conv_mmio | TEST-004, TEST-006 | Mô phỏng, đột biến | CFG-C |
| REQ-RESET-001 | Mọi module accelerator | TEST-004 | Mô phỏng | CFG-C |
| REQ-IF-001 | soc_top | TEST-001, TEST-005 | Mô phỏng, lint | CFG-C |
| REQ-PERF-001 | ctrl_status, conv_core | TEST-001, TEST-002, TEST-003, TEST-004 | Đếm chu kỳ đo được | CFG-C |
| REQ-PERF-002 | software/impl_c.S | TEST-001, TEST-002, TEST-003 | Đếm truy cập bus | CFG-C |
| REQ-PERF-003 | soc_top, chương trình C | TEST-001, TEST-002 | So số chu kỳ với log Implementation A | CFG-C |
| REQ-INT-001 | software/impl_c.S | TEST-001, TEST-002, TEST-003 | Đếm phép so sánh, kiểm tra LED | CFG-C |
| REQ-INT-002 | sim/script/soc_top_gen_vectors.py | TEST-001, TEST-002 | `cmp` dmem.hex và bản dump đầu ra với Implementation A | CFG-C |
| REQ-VER-001 | sim/pat.list | TEST-001, TEST-002, TEST-003, TEST-004 | Báo cáo regression | CFG-C |
| REQ-RTL-001 | rtl/ctrl_status.v, mul_core.v, conv_core.v, conv_mmio.v, soc_top.v | TEST-005 | Lint, kiểm tra mã | Tất cả |

## 20. Giả định, phụ thuộc và quyết định

Mọi quyết định thiết kế đã được người dùng giao cho trợ lý ngày 2026-11-13 ("Toàn bộ tôi đều cho bạn tự quyết").

| Mã | Loại | Giả định / phụ thuộc / quyết định chưa giải quyết | Ảnh hưởng kỹ thuật / phiên bản / cấu hình | Giải quyết / trạng thái |
|---|---|---|---|---|
| ASM-001 | Giả định | Các ứng dụng thực tế ở mục 1.4 chỉ mang tính minh họa; môn học không nêu sản phẩm | Giải thích giới hạn 16 x 16 và giao diện hỏi vòng | Đóng |
| DEC-001 | Quyết định | Bản đồ thanh ghi viết ở mục 11.1, không dùng workbook CSR của VLSIT (khác quy tắc R-016) | REF-001 cố định bản đồ; bus không phải APB; máy chưa cài openpyxl | Đóng |
| DEC-002 | Quyết định | FSMD điều khiển vòng lặp với một bộ nhân, mỗi lúc một phép nhân (3 chu kỳ mỗi tap) thay vì lõi pipeline 12 chu kỳ mỗi điểm của conv_core_spec.pdf | 28 chu kỳ mỗi đầu ra thay vì 12; điều khiển đơn giản hơn; vẫn một bộ nhân | Đóng (yêu cầu người dùng) |
| DEC-003 | Quyết định | Hợp đồng timing: BUSY 28N + 1, DONE tại START + 28N + 2 | Mô hình và kiểm tra của testbench | Đóng |
| DEC-004 | Quyết định | Kích thước sai: không tính toán, DONE tại START + 2; ghi dữ liệu và đọc OUT_DATA khi BUSY bị bỏ / đọc 0; vẫn cho phép ghi W, H và con trỏ khi BUSY (W, H được chốt tại START) | Hành vi lỗi xác định | Đóng |
| DEC-005 | Quyết định | Verilog-2005 và cách đặt tên của nền dùng lại (`i_`/`o_`, `i_clk`, `i_rst_n`, tham số `ENABLE_*`) thay vì SystemVerilog và tên `PARA_` / `i_clk_` cộng tên miền của VLSIT | Nhất quán với 29 module dùng lại và môi trường mô phỏng sẵn có | Đóng |
| DEC-006 | Quyết định | Testbench hệ thống đọc các tên phân cấp bắt buộc của REF-003 để đo accelerator (số phép nhân, BUSY, độ trễ), giống cách Implementation A đã đọc `u_dec.o_unmapped` | Cần cho các phép đo của REF-001; không phải kiểm tra chức năng bên trong | Đóng |
| DEC-007 | Quyết định | Thêm TC_SOC_TOP_003 (kernel Laplacian) sau hai test của Implementation A để có ba kernel, trong đó có giá trị âm; không làm đổi chuỗi ngẫu nhiên của TC_SOC_TOP_001/002 | REQ-VER-001 | Đóng |
| OPEN-001 | Quyết định chưa giải quyết | Đặc tả chuẩn chỉ có tiếng Anh (VLSIT R-005); quy tắc project yêu cầu tài liệu song ngữ | Chỉ ảnh hưởng tài liệu | Đóng 2026-11-13: đã thêm bản tiếng Việt này |
| OPEN-002 | Quyết định chưa giải quyết | `rtl/fpga_top.v` và luồng FPGA chưa chỉnh cho Implementation C | Trình diễn FPGA | Mở |
| OPEN-003 | Quyết định chưa giải quyết | Chưa tổng hợp: chưa đo Fmax, diện tích và công suất của A và C | Milestone có thể yêu cầu so sánh tài nguyên | Mở |
| DEP-001 | Phụ thuộc | QuestaSim 2021.2 và Python 3 cho `make gen_data` | Luồng mô phỏng | Có sẵn |
| DEP-002 | Phụ thuộc | RTL Implementation A được dùng lại nguyên vẹn | Nền tảng | Đã chép 2026-11-13 |

## 21. Thuật ngữ

| Thuật ngữ / viết tắt | Định nghĩa |
|---|---|
| FSMD | Máy trạng thái hữu hạn kèm datapath (finite-state machine with datapath) |
| N | Số điểm ảnh đầu ra, (W-2)(H-2) |
| Tap | Một vị trí trong kernel (kr, kc), chỉ số kr * 3 + kc |
| MMIO | Vào/ra ánh xạ bộ nhớ (memory-mapped input/output) |
| BUSY / DONE | Bit 0 / 1 của CONV_STATUS |
| Implementation A / B / C | Chỉ phần mềm / dùng IP một bộ nhân / accelerator tích chập (REF-001) |
| Độ trễ tính toán | Số chu kỳ từ lệnh store START tới chu kỳ đầu tiên có DONE = 1 |

## 22. Tài liệu tham khảo dùng để định hình mẫu

1. Skill microspec ASIC IP của VLSIT (`vlsit-asic-ip-microspec`), mẫu 22 mục, dùng cho cấu trúc tài liệu này.
2. Arm, [Introducing the Arm architecture](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf): phân biệt đặc tả kiến trúc và tài liệu sản phẩm.
3. Synopsys, [What Is Static Timing Analysis?](https://www.synopsys.com/glossary/what-is-static-timing-analysis.html): khái niệm false path và multicycle path.
