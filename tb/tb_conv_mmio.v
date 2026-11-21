// ---------------------------------------------------------------------------
// Module   : tb_conv_mmio
// Function : Self-checking unit testbench of conv_mmio, the CONV accelerator
//            of Implementation C (register file, local memories, ctrl_status,
//            loop-controlled conv_core with one mul_core). Drives the MMIO
//            slave port (i_we, i_re, i_off, i_wdata) one access per cycle and
//            compares o_rdata / o_hit against the golden model in every
//            cycle, so register values, auto-increment, BUSY/DONE timing
//            (28*N + 1 BUSY cycles), access rules while BUSY, out-of-range
//            pointers, invalid dimensions and the convolution results are all
//            checked through the public port.
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md
// ---------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_conv_mmio;

  // ==========================================================================
  // 1. Declaration
  // ==========================================================================
  parameter CLK_PERIOD   = 20;
  parameter RESET_CYCLES = 3;
  parameter TIMEOUT_NS   = 2_000_000;
  parameter CHK_DLY      = 1;

  localparam OFF_CTRL     = 6'd0;
  localparam OFF_STATUS   = 6'd1;
  localparam OFF_WIDTH    = 6'd2;
  localparam OFF_HEIGHT   = 6'd3;
  localparam OFF_IMG_ADDR = 6'd4;
  localparam OFF_IMG_DATA = 6'd5;
  localparam OFF_KER_ADDR = 6'd6;
  localparam OFF_KER_DATA = 6'd7;
  localparam OFF_OUT_ADDR = 6'd8;
  localparam OFF_OUT_DATA = 6'd9;

  wire        clk;       // u_clk_rst
  wire        rst_n;     // u_clk_rst
  wire [31:0] clk_cnt;   // u_clk_rst
  wire        we;        // u_drv
  wire        re;        // u_drv
  wire [5:0]  off;       // u_drv
  wire [31:0] wdata;     // u_drv
  wire [31:0] rdata;     // u_dut
  wire        hit;       // u_dut
  wire        s_we;      // u_mon
  wire        s_re;      // u_mon
  wire [5:0]  s_off;     // u_mon
  wire [31:0] s_wdata;   // u_mon
  wire [31:0] s_rdata;   // u_mon
  wire        s_hit;     // u_mon
  wire [63:0] s_time;    // u_mon

  reg  [8*32-1:0] test_id;

  // ==========================================================================
  // 2. DUT Instance
  // ==========================================================================
  conv_mmio u_dut (
    .i_clk   (clk),
    .i_reset (~rst_n),
    .i_we    (we),
    .i_re    (re),
    .i_off   (off),
    .i_wdata (wdata),
    .o_rdata (rdata),
    .o_hit   (hit)
  );

  // ==========================================================================
  // 3. Clock Generation
  // ==========================================================================
  tb_conv_mmio_clk_rst #(
    .CLK_PERIOD   (CLK_PERIOD),
    .RESET_CYCLES (RESET_CYCLES)
  ) u_clk_rst (
    .clk     (clk),
    .rst_n   (rst_n),
    .clk_cnt (clk_cnt)
  );

  // ==========================================================================
  // 4. Init Reset
  // ==========================================================================
  // Active-high asynchronous reset of the DUT = ~rst_n. Register file and
  // BUSY/DONE are reset; the local memories keep their content.
  task reset_dut;
    begin
      if ($time == 0) begin
        #1;
      end
      u_drv.idle;
      u_clk_rst.assert_reset;
      u_clk_rst.release_reset;
      u_chk.sync;
    end
  endtask

  // ==========================================================================
  // 5. Golden Reference Model
  // ==========================================================================
  tb_conv_mmio_model u_model (
    .clk     (clk),
    .rst_n   (rst_n),
    .s_we    (s_we),
    .s_re    (s_re),
    .s_off   (s_off),
    .s_wdata (s_wdata)
  );

  // ==========================================================================
  // 6. Checker
  // ==========================================================================
  tb_conv_mmio_mon u_mon (
    .clk     (clk),
    .rst_n   (rst_n),
    .we      (we),
    .re      (re),
    .off     (off),
    .wdata   (wdata),
    .rdata   (rdata),
    .hit     (hit),
    .s_we    (s_we),
    .s_re    (s_re),
    .s_off   (s_off),
    .s_wdata (s_wdata),
    .s_rdata (s_rdata),
    .s_hit   (s_hit),
    .s_time  (s_time)
  );

  tb_conv_mmio_chk #(
    .CHK_DLY (CHK_DLY)
  ) u_chk (
    .clk     (clk),
    .rst_n   (rst_n),
    .s_we    (s_we),
    .s_re    (s_re),
    .s_off   (s_off),
    .s_wdata (s_wdata),
    .s_rdata (s_rdata),
    .s_hit   (s_hit),
    .s_time  (s_time)
  );

  tb_conv_mmio_log u_log (
    .clk_cnt (clk_cnt)
  );

  // ==========================================================================
  // 7. Helper Functions
  // ==========================================================================
  function [8*10-1:0] reg_name(input [5:0] o);
    begin
      case (o)
        OFF_CTRL     : reg_name = "CTRL";
        OFF_STATUS   : reg_name = "STATUS";
        OFF_WIDTH    : reg_name = "IMG_WIDTH";
        OFF_HEIGHT   : reg_name = "IMG_HEIGHT";
        OFF_IMG_ADDR : reg_name = "IMG_ADDR";
        OFF_IMG_DATA : reg_name = "IMG_DATA";
        OFF_KER_ADDR : reg_name = "KER_ADDR";
        OFF_KER_DATA : reg_name = "KER_DATA";
        OFF_OUT_ADDR : reg_name = "OUT_ADDR";
        OFF_OUT_DATA : reg_name = "OUT_DATA";
        default      : reg_name = "UNMAPPED";
      endcase
    end
  endfunction

  // ==========================================================================
  // 8. Tasks
  // ==========================================================================
  tb_conv_mmio_drv u_drv (
    .clk     (clk),
    .clk_cnt (clk_cnt),
    .we      (we),
    .re      (re),
    .off     (off),
    .wdata   (wdata)
  );

  task mmio_write(input [5:0] o, input [31:0] d);
    begin
      u_drv.write(o, d);
      u_chk.sync;
    end
  endtask

  task mmio_read(input [5:0] o);
    begin
      u_drv.read(o);
      u_chk.sync;
    end
  endtask

  task wait_cycles(input integer n);
    begin
      u_drv.wait_cycles(n);
      u_chk.sync;
    end
  endtask

  // Reads every register offset 0..9 plus two unmapped offsets
  task read_all_regs;
    integer o;
    begin
      for (o = 0; o <= 9; o = o + 1) begin
        mmio_read(o);
      end
      mmio_read(6'd10);
      mmio_read(6'd63);
    end
  endtask

  // IMG_ADDR = 0, then n pixels: pix(i) = (seed + i * step) mod 256, the
  // upper 24 bits of each write set to 0xA5A5A5 (must be ignored)
  task load_image(input integer n, input integer seed, input integer step);
    integer i;
    begin
      mmio_write(OFF_IMG_ADDR, 32'd0);
      for (i = 0; i < n; i = i + 1) begin
        mmio_write(OFF_IMG_DATA, {24'hA5A5A5, 8'd0} | ((seed + i * step) & 8'hFF));
      end
    end
  endtask

  // KER_ADDR = 0, then the nine coefficients k0..k8 (signed 8-bit in bits 7:0)
  task load_kernel(input [7:0] k0, input [7:0] k1, input [7:0] k2,
                   input [7:0] k3, input [7:0] k4, input [7:0] k5,
                   input [7:0] k6, input [7:0] k7, input [7:0] k8);
    begin
      mmio_write(OFF_KER_ADDR, 32'd0);
      mmio_write(OFF_KER_DATA, {24'h000000, k0});
      mmio_write(OFF_KER_DATA, {24'h000000, k1});
      mmio_write(OFF_KER_DATA, {24'h000000, k2});
      mmio_write(OFF_KER_DATA, {24'h000000, k3});
      mmio_write(OFF_KER_DATA, {24'h000000, k4});
      mmio_write(OFF_KER_DATA, {24'h000000, k5});
      mmio_write(OFF_KER_DATA, {24'h000000, k6});
      mmio_write(OFF_KER_DATA, {24'h000000, k7});
      mmio_write(OFF_KER_DATA, {24'h000000, k8});
    end
  endtask

  // OUT_ADDR = 0, then n reads of OUT_DATA
  task read_outputs(input integer n);
    integer i;
    begin
      mmio_write(OFF_OUT_ADDR, 32'd0);
      for (i = 0; i < n; i = i + 1) begin
        mmio_read(OFF_OUT_DATA);
      end
    end
  endtask

  task init_test(input [8*32-1:0] id, input [8*96-1:0] objective);
    begin
      test_id = id;
      u_log.init;
      $display("[TEST] %0s: %0s", id, objective);
      $display("[TEST] DUT conv_mmio; ports i_clk, i_reset, i_we, i_re, i_off, i_wdata, o_rdata, o_hit; spec doc/spec/riscv_soc_conv3x3_design_spec.md");
      $display("[TEST] Time: t in ns, clk = rising edges since time 0 (never reset); one access per cycle driven at posedge+1, sample at negedge");
      $display("[TEST] Checks: expected values from u_model; o_rdata checked on every read and watched in every idle cycle (off = CONV_STATUS), o_hit watched in every cycle");
    end
  endtask

  task end_test;
    begin
      u_log.summary;
      $finish;
    end
  endtask

  // ==========================================================================
  // 9. Main Program Body
  // ==========================================================================
  `include "run_test.v"

  initial begin
    #TIMEOUT_NS;
    u_log.error_msg($time, "TIMEOUT", "test did not finish");
    end_test;
  end

endmodule
