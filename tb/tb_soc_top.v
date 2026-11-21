// ---------------------------------------------------------------------------
// Module   : tb_soc_top
// Function : Self-checking testbench of soc_top (Implementation C). Loads
//            the program C image into u_dut.u_imem.mem and a test DMEM image
//            into u_dut.u_dmem.mem with $readmemh while reset is held (as
//            the specification requires), releases reset, runs the CPU until
//            the halt loop, dumps DMEM with $writememh and checks C, the
//            status word, untouched input regions and o_led against the
//            golden model. u_acc additionally measures and checks the CONV
//            accelerator (products of the single multiplier, output writes,
//            BUSY cycles, compute latency, CPU-HW access count).
//            Reused from Implementation A; only the program, ENABLE_CONV = 1
//            and u_acc differ.
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md
// Data     : sim/script/soc_top_gen_vectors.py (make gen_data)
// ---------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_soc_top;

  // ==========================================================================
  // 1. Declaration
  // ==========================================================================
  parameter CLK_PERIOD   = 20;
  parameter RESET_CYCLES = 5;
  parameter TIMEOUT_NS   = 10_000_000;
  parameter CHK_DLY      = 1;

  wire        clk;            // u_clk_rst
  wire        rst_n;          // u_clk_rst
  wire [31:0] clk_cnt;        // u_clk_rst
  wire [31:0] gpio_pins;      // u_drv
  wire [31:0] led;            // u_dut
  wire [31:0] pc;             // u_dut
  wire        insn_vld;       // u_dut
  wire [31:0] s_led;          // u_mon
  wire [31:0] s_pc;           // u_mon
  wire        s_insn_vld;     // u_mon
  wire        s_unmapped;     // u_mon
  wire        s_mmio_subword; // u_mon
  wire [63:0] s_time;         // u_mon
  wire        s_halt;         // u_mon
  wire        s_pix_vld;      // u_mon
  wire [31:0] s_pix_idx;      // u_mon
  wire [31:0] s_pix_c;        // u_mon
  wire [31:0] s_pix_golden;   // u_mon

  reg  [8*32-1:0]  test_id;
  reg  [8*256-1:0] imem_file;
  reg  [8*256-1:0] dmem_file;
  reg  [8*256-1:0] dump_file;
  reg  [8*320-1:0] text;
  integer          rst_clk;       // clk_cnt at reset release

  // ==========================================================================
  // 2. DUT Instance
  // ==========================================================================
  soc_top #(
    .ENABLE_MUL     (0),
    .ENABLE_CONV    (1),
    .IMEM_INIT_FILE (""),
    .DMEM_INIT_FILE ("")
  ) u_dut (
    .i_clk       (clk),
    .i_rst_n     (rst_n),
    .i_gpio_pins (gpio_pins),
    .o_led       (led),
    .o_pc_debug  (pc),
    .o_insn_vld  (insn_vld)
  );

  // ==========================================================================
  // 3. Clock Generation
  // ==========================================================================
  tb_soc_top_clk_rst #(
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
  // Reset with memory load: both images are loaded after time 0 while reset
  // is held; the model takes the same DMEM image.
  task reset_dut(input [8*256-1:0] imem_path, input [8*256-1:0] dmem_path);
    begin
      imem_file = imem_path;
      dmem_file = dmem_path;
      // +IMEM / +IN replace the firmware or the data image (mutation tests)
      if ($value$plusargs("IMEM=%s", imem_file)) begin
      end
      if ($value$plusargs("IN=%s", dmem_file)) begin
      end
      if ($time == 0) begin
        #1;
      end
      u_drv.idle;
      u_clk_rst.assert_reset;
      $readmemh(imem_file, u_dut.u_imem.mem);
      $readmemh(dmem_file, u_dut.u_dmem.mem);
      u_model.load(dmem_file);
      $sformat(text, "IMEM <- %0s", imem_file);
      u_log.info($time, "LOAD", text);
      $sformat(text, "DMEM <- %0s (H=%0d W=%0d)", dmem_file, u_model.exp_h, u_model.exp_w);
      u_log.info($time, "LOAD", text);
      u_acc.init;
      u_clk_rst.release_reset;
      rst_clk = clk_cnt;
    end
  endtask

  // ==========================================================================
  // 5. Golden Reference Model
  // ==========================================================================
  tb_soc_top_model u_model ();

  // ==========================================================================
  // 6. Checker
  // ==========================================================================
  tb_soc_top_mon u_mon (
    .clk            (clk),
    .rst_n          (rst_n),
    .led            (led),
    .pc             (pc),
    .insn_vld       (insn_vld),
    .unmapped       (u_dut.u_dec.o_unmapped),
    .mmio_subword   (u_dut.u_dec.o_mmio_subword),
    .bus_addr       (u_dut.bus_addr),
    .bus_re         (u_dut.bus_re),
    .bus_rdata      (u_dut.bus_rdata),
    .s_led          (s_led),
    .s_pc           (s_pc),
    .s_insn_vld     (s_insn_vld),
    .s_unmapped     (s_unmapped),
    .s_mmio_subword (s_mmio_subword),
    .s_time         (s_time),
    .s_halt         (s_halt),
    .s_pix_vld      (s_pix_vld),
    .s_pix_idx      (s_pix_idx),
    .s_pix_c        (s_pix_c),
    .s_pix_golden   (s_pix_golden)
  );

  tb_soc_top_chk #(
    .CHK_DLY (CHK_DLY)
  ) u_chk (
    .clk            (clk),
    .rst_n          (rst_n),
    .s_led          (s_led),
    .s_insn_vld     (s_insn_vld),
    .s_unmapped     (s_unmapped),
    .s_mmio_subword (s_mmio_subword),
    .s_time         (s_time),
    .s_pix_vld      (s_pix_vld),
    .s_pix_idx      (s_pix_idx),
    .s_pix_c        (s_pix_c),
    .s_pix_golden   (s_pix_golden)
  );

  tb_soc_top_acc #(
    .CHK_DLY (CHK_DLY)
  ) u_acc (
    .clk       (clk),
    .rst_n     (rst_n),
    .clk_cnt   (clk_cnt),
    .conv_we   (u_dut.conv_we),
    .conv_re   (u_dut.conv_re),
    .conv_off  (u_dut.conv_off),
    .cs_start  (u_dut.g_conv.u_conv.u_cs.o_start),
    .cs_busy   (u_dut.g_conv.u_conv.u_cs.o_busy),
    .cs_done   (u_dut.g_conv.u_conv.u_cs.o_done),
    .mul_start (u_dut.g_conv.u_conv.u_core.u_mul.i_start),
    .out_we    (u_dut.g_conv.u_conv.u_core.o_out_we)
  );

  tb_soc_top_log u_log (
    .clk_cnt (clk_cnt)
  );

  // ==========================================================================
  // 7. Helper Functions
  // ==========================================================================

  // ==========================================================================
  // 8. Tasks
  // ==========================================================================
  tb_soc_top_drv u_drv (
    .clk       (clk),
    .gpio_pins (gpio_pins)
  );

  // Let the CPU run until the halt loop, then dump DMEM and check
  task run_to_halt;
    begin
      while (s_halt !== 1'b1) begin
        @(negedge clk);
      end
      #CHK_DLY;
      $sformat(text, "CPU in halt loop at PC 0x%h", s_pc);
      u_log.info(s_time, "HALT", text);
      $writememh(dump_file, u_dut.u_dmem.mem);
      $sformat(text, "DMEM -> %0s", dump_file);
      u_log.info(s_time, "DUMP", text);
      u_chk.final_check(dump_file);
      u_acc.final_check(s_time);
      $sformat(text, "end-to-end program cycles (reset release -> halt detected) = %0d", clk_cnt - rst_clk);
      u_log.info(s_time, "METRIC", text);
    end
  endtask

  task init_test(input [8*32-1:0] id, input [8*96-1:0] objective);
    begin
      test_id = id;
      $sformat(dump_file, "../doc/database/output/%0s_dmem.hex", id);
      if ($value$plusargs("OUT=%s", dump_file)) begin
      end
      u_log.init;
      $display("[TEST] %0s: %0s", id, objective);
      $display("[TEST] DUT soc_top (ENABLE_MUL=0, ENABLE_CONV=1); ports i_clk, i_rst_n, i_gpio_pins, o_led, o_pc_debug, o_insn_vld; spec doc/spec/riscv_soc_conv3x3_design_spec.md");
      $display("[TEST] Time: t in ns, clk = rising edges since time 0 (never reset); drive at posedge+1, sample at negedge");
      $display("[TEST] Checks: expected values from u_model (convolution of the applied IMG/K); DMEM read through $writememh after halt");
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
    u_log.error_msg($time, "TIMEOUT", "program did not reach the halt loop");
    end_test;
  end

endmodule
