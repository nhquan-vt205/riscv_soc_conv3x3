// ---------------------------------------------------------------------------
// Test case : TC_CONV_MMIO_001
// Objective : CONV accelerator unit test through its MMIO port: reset values,
//             register access, image/kernel load with auto-increment and
//             range rules, convolution results and BUSY/DONE timing, access
//             rules while BUSY, invalid dimensions, 16x16 extreme values and
//             reset during a run. Included in tb_conv_mmio as run_test.v;
//             stimulus only (expected values come from u_model).
// ---------------------------------------------------------------------------
initial begin
  init_test("TC_CONV_MMIO_001", "CONV MMIO registers, local memories and loop-controlled core");
  u_log.item("CONV accelerator MMIO behavior");

  begin : reset_values
    u_log.sub1("Reset values and address decode");
    u_log.goal("All registers read their reset value; offsets 10 and 63 are not hit and read 0");
    reset_dut;
    read_all_regs;
  end

  begin : register_access
    u_log.sub1("Register read/write");
    u_log.goal("W, H and pointers hold 32 bits; CTRL reads 0; START = 0 does not start");
    mmio_write(OFF_WIDTH,    32'hDEAD_BEEF);
    mmio_write(OFF_HEIGHT,   32'h1234_5678);
    mmio_write(OFF_IMG_ADDR, 32'h8000_0001);
    mmio_write(OFF_KER_ADDR, 32'h0000_0100);
    mmio_write(OFF_OUT_ADDR, 32'hFFFF_FFFF);
    mmio_write(OFF_CTRL,     32'hFFFF_FFFE);
    mmio_write(6'd12,        32'h0000_0001);
    read_all_regs;
  end

  begin : memory_load
    u_log.sub1("Image and kernel load");
    u_log.goal("Data writes store bits 7:0 and increment; reads are zero-/sign-extended without increment; out-of-range writes ignored");
    load_image(4, 8'hFE, 1);
    mmio_write(OFF_IMG_ADDR, 32'd1);
    mmio_read(OFF_IMG_DATA);
    mmio_read(OFF_IMG_DATA);
    mmio_read(OFF_IMG_ADDR);
    load_kernel(8'h80, 8'h7F, 8'hFF, 8'h00, 8'h01, 8'hFE, 8'h40, 8'hC0, 8'h05);
    mmio_read(OFF_KER_ADDR);
    mmio_write(OFF_KER_ADDR, 32'd0);
    mmio_read(OFF_KER_DATA);
    mmio_write(OFF_KER_ADDR, 32'd2);
    mmio_read(OFF_KER_DATA);
    mmio_write(OFF_KER_ADDR, 32'd9);
    mmio_write(OFF_KER_DATA, 32'h0000_0011);
    mmio_read(OFF_KER_ADDR);
    mmio_read(OFF_KER_DATA);
    mmio_write(OFF_IMG_ADDR, 32'd256);
    mmio_write(OFF_IMG_DATA, 32'h0000_0022);
    mmio_read(OFF_IMG_ADDR);
    mmio_read(OFF_IMG_DATA);
    mmio_write(OFF_IMG_ADDR, 32'h0001_0000);
    mmio_write(OFF_IMG_DATA, 32'h0000_0033);
    mmio_read(OFF_IMG_ADDR);
  end

  begin : conv_3x3
    u_log.sub1("Convolution 3x3 image");
    u_log.goal("N = 1: BUSY 29 cycles then DONE; OUT_DATA holds the single result; out-of-range OUT_ADDR reads 0");
    mmio_write(OFF_WIDTH,  32'd3);
    mmio_write(OFF_HEIGHT, 32'd3);
    load_image(9, 8'hF0, 3);
    load_kernel(8'hFF, 8'h02, 8'hFD, 8'h04, 8'h80, 8'h7F, 8'h00, 8'hF9, 8'h08);
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(35);
    read_outputs(1);
    mmio_read(OFF_OUT_ADDR);
    mmio_write(OFF_OUT_ADDR, 32'd196);
    mmio_read(OFF_OUT_DATA);
    mmio_read(OFF_OUT_ADDR);
  end

  begin : conv_5x4
    u_log.sub1("Convolution 5x4 image and access while BUSY");
    u_log.goal("N = 6: data writes, OUT_DATA reads and START are ignored while BUSY; W change while BUSY does not affect the run; restart clears DONE");
    mmio_write(OFF_WIDTH,  32'd5);
    mmio_write(OFF_HEIGHT, 32'd4);
    load_image(20, 8'h11, 37);
    load_kernel(8'h01, 8'hFE, 8'h03, 8'hFC, 8'h05, 8'hFA, 8'h07, 8'hF8, 8'h09);
    mmio_write(OFF_OUT_ADDR, 32'd0);
    mmio_write(OFF_IMG_ADDR, 32'd0);
    mmio_write(OFF_KER_ADDR, 32'd0);
    mmio_write(OFF_CTRL, 32'd1);
    mmio_read(OFF_STATUS);
    mmio_write(OFF_IMG_DATA, 32'h0000_00AA);
    mmio_write(OFF_KER_DATA, 32'h0000_00BB);
    mmio_read(OFF_OUT_DATA);
    mmio_read(OFF_IMG_ADDR);
    mmio_read(OFF_KER_ADDR);
    mmio_read(OFF_OUT_ADDR);
    mmio_write(OFF_CTRL, 32'd1);
    mmio_write(OFF_WIDTH, 32'd16);
    wait_cycles(200);
    mmio_write(OFF_WIDTH, 32'd5);
    read_outputs(6);
    mmio_read(OFF_IMG_DATA);
    mmio_write(OFF_CTRL, 32'd1);
    mmio_read(OFF_STATUS);
    wait_cycles(170);
    read_outputs(6);
  end

  begin : invalid_size
    u_log.sub1("Invalid image size");
    u_log.goal("W or H outside 3..16 (full 32 bits): BUSY 1 cycle, DONE, no computation");
    mmio_write(OFF_WIDTH,  32'd2);
    mmio_write(OFF_HEIGHT, 32'd8);
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(4);
    mmio_write(OFF_WIDTH,  32'd8);
    mmio_write(OFF_HEIGHT, 32'd17);
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(4);
    mmio_write(OFF_WIDTH,  32'h0001_0005);
    mmio_write(OFF_HEIGHT, 32'd5);
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(4);
    read_outputs(2);
  end

  begin : conv_16x16_extreme
    u_log.sub1("Convolution 16x16 extreme values");
    u_log.goal("N = 196: all pixels 255 with kernel -128 and with kernel 127 give the extreme sums");
    mmio_write(OFF_WIDTH,  32'd16);
    mmio_write(OFF_HEIGHT, 32'd16);
    load_image(256, 8'hFF, 0);
    load_kernel(8'h80, 8'h80, 8'h80, 8'h80, 8'h80, 8'h80, 8'h80, 8'h80, 8'h80);
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(5500);
    read_outputs(196);
    load_kernel(8'h7F, 8'h7F, 8'h7F, 8'h7F, 8'h7F, 8'h7F, 8'h7F, 8'h7F, 8'h7F);
    load_image(256, 8'h03, 97);
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(5500);
    read_outputs(196);
  end

  begin : reset_while_busy
    u_log.sub1("Reset during a run");
    u_log.goal("Reset clears registers, BUSY and DONE; image and kernel memories keep their content");
    mmio_write(OFF_CTRL, 32'd1);
    wait_cycles(50);
    reset_dut;
    read_all_regs;
    mmio_write(OFF_IMG_ADDR, 32'd255);
    mmio_read(OFF_IMG_DATA);
    mmio_write(OFF_KER_ADDR, 32'd8);
    mmio_read(OFF_KER_DATA);
  end

  end_test;
end
