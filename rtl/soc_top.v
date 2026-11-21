// ---------------------------------------------------------------------------
// Module   : soc_top
// Function : Implementation C SoC, wiring only: single-cycle RV32I CPU,
//            instruction ROM, MMIO decoder, data RAM, GPIO/LED, a disabled
//            MUL slot and the CONV accelerator slot (g_conv.u_conv, MMIO
//            group 2). Every CPU data access goes through the decoder,
//            which also slices all target addresses.
//            Supported: ENABLE_MUL = 0, ENABLE_CONV = 0 (Implementation A
//            behaviour) or 1 (Implementation C, default).
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md (5.2, 6.2, 8, REQ-IF-001)
// Diagram  : doc/spec/figures/soc_block_diagram.svg
// ---------------------------------------------------------------------------
module soc_top #(
  parameter ENABLE_MUL     = 0,
  parameter ENABLE_CONV    = 1,
  parameter IMEM_INIT_FILE = "imem.hex",
  parameter DMEM_INIT_FILE = ""
) (
  input  wire        i_clk,
  input  wire        i_rst_n,
  input  wire [31:0] i_gpio_pins,
  output wire [31:0] o_led,
  output wire [31:0] o_pc_debug,
  output wire        o_insn_vld
);

  // Active-high asynchronous reset for gpio_led and the CONV accelerator
  wire        rst;

  // Instruction fetch
  wire [31:0] imem_addr;
  wire [31:0] imem_rdata;

  // Data bus (names probed by the testbench)
  wire [31:0] bus_addr;
  wire [31:0] bus_wdata;
  wire [3:0]  bus_be;
  wire        bus_we;
  wire        bus_re;
  wire [31:0] bus_rdata;

  // Decoder <-> targets
  wire [9:0]  dmem_addr;
  wire        dmem_we;
  wire [31:0] dmem_rdata;
  wire [5:0]  gpio_off;
  wire        gpio_we;
  wire [31:0] gpio_rdata;
  wire        gpio_hit;
  wire [31:0] mul_rdata;
  wire        mul_hit;
  wire        conv_we;
  wire        conv_re;
  wire [5:0]  conv_off;
  wire [31:0] conv_rdata;
  wire        conv_hit;

  assign rst = ~i_rst_n;

  // synthesis translate_off
  initial begin
    if ((ENABLE_MUL != 0) || ((ENABLE_CONV != 0) && (ENABLE_CONV != 1))) begin
      $display("ERROR: soc_top supports ENABLE_MUL = 0 and ENABLE_CONV = 0 or 1 only");
      $finish;
    end
  end
  // synthesis translate_on

  // IP slots: MUL disabled (read 0, never hit); CONV optional
  generate
    if (ENABLE_MUL == 0) begin : g_no_mul
      assign mul_rdata = 32'h0000_0000;
      assign mul_hit   = 1'b0;
    end
    if (ENABLE_CONV == 0) begin : g_no_conv
      assign conv_rdata = 32'h0000_0000;
      assign conv_hit   = 1'b0;
    end else begin : g_conv
      conv_mmio u_conv (
        .i_clk   (i_clk),
        .i_reset (rst),
        .i_we    (conv_we),
        .i_re    (conv_re),
        .i_off   (conv_off),
        .i_wdata (bus_wdata),
        .o_rdata (conv_rdata),
        .o_hit   (conv_hit)
      );
    end
  endgenerate

  // CPU: active-low reset connected directly
  single_cycle u_cpu (
    .i_clk        (i_clk),
    .i_reset      (i_rst_n),
    .o_imem_addr  (imem_addr),
    .i_imem_rdata (imem_rdata),
    .o_bus_addr   (bus_addr),
    .o_bus_wdata  (bus_wdata),
    .o_bus_be     (bus_be),
    .o_bus_we     (bus_we),
    .o_bus_re     (bus_re),
    .i_bus_rdata  (bus_rdata),
    .o_pc_debug   (o_pc_debug),
    .o_insn_vld   (o_insn_vld)
  );

  imem #(
    .INIT_FILE (IMEM_INIT_FILE)
  ) u_imem (
    .i_addr  (imem_addr),
    .o_rdata (imem_rdata)
  );

  mmio_decoder u_dec (
    .i_addr         (bus_addr),
    .i_we           (bus_we),
    .i_re           (bus_re),
    .i_be           (bus_be),
    .o_rdata        (bus_rdata),
    .o_dmem_we      (dmem_we),
    .o_dmem_addr    (dmem_addr),
    .i_dmem_rdata   (dmem_rdata),
    .o_gpio_we      (gpio_we),
    .o_gpio_re      (),
    .o_gpio_off     (gpio_off),
    .i_gpio_rdata   (gpio_rdata),
    .i_gpio_hit     (gpio_hit),
    .o_mul_we       (),
    .o_mul_re       (),
    .o_mul_off      (),
    .i_mul_rdata    (mul_rdata),
    .i_mul_hit      (mul_hit),
    .o_conv_we      (conv_we),
    .o_conv_re      (conv_re),
    .o_conv_off     (conv_off),
    .i_conv_rdata   (conv_rdata),
    .i_conv_hit     (conv_hit),
    .o_unmapped     (),
    .o_mmio_subword ()
  );

  dmem #(
    .INIT_FILE (DMEM_INIT_FILE)
  ) u_dmem (
    .i_clk   (i_clk),
    .i_addr  (dmem_addr),
    .i_wdata (bus_wdata),
    .i_be    (bus_be),
    .i_we    (dmem_we),
    .o_rdata (dmem_rdata)
  );

  gpio_led u_gpio (
    .i_clk       (i_clk),
    .i_reset     (rst),
    .i_we        (gpio_we),
    .i_off       (gpio_off),
    .i_wdata     (bus_wdata),
    .o_rdata     (gpio_rdata),
    .o_hit       (gpio_hit),
    .i_gpio_pins (i_gpio_pins),
    .o_led       (o_led)
  );

endmodule
