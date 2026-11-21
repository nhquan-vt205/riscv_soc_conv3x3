// ---------------------------------------------------------------------------
// Module   : mmio_decoder
// Function : Single address decoder of the SoC, purely combinational.
//            DMEM branch: addr[31:16] = 0x0000 (addr[15:12] ignored, alias).
//            MMIO branch: addr[31:16] = 0x4000 and addr[15:12] = 0; group
//            addr[11:8]: 0 GPIO, 1 MUL, 2 CONV. Slices the local address of
//            every target, gates we/re, selects read data (default 0) and
//            raises testbench-only unmapped / sub-word MMIO flags.
// Spec     : doc/spec/architecture/mmio_decoder_spec.md
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module mmio_decoder (
  input  wire [31:0] i_addr,
  input  wire        i_we,
  input  wire        i_re,
  input  wire [3:0]  i_be,
  output wire [31:0] o_rdata,
  output wire        o_dmem_we,
  output wire [9:0]  o_dmem_addr,
  input  wire [31:0] i_dmem_rdata,
  output wire        o_gpio_we,
  output wire        o_gpio_re,
  output wire [5:0]  o_gpio_off,
  input  wire [31:0] i_gpio_rdata,
  input  wire        i_gpio_hit,
  output wire        o_mul_we,
  output wire        o_mul_re,
  output wire [5:0]  o_mul_off,
  input  wire [31:0] i_mul_rdata,
  input  wire        i_mul_hit,
  output wire        o_conv_we,
  output wire        o_conv_re,
  output wire [5:0]  o_conv_off,
  input  wire [31:0] i_conv_rdata,
  input  wire        i_conv_hit,
  output wire        o_unmapped,
  output wire        o_mmio_subword
);

  localparam DMEM_HI    = 16'h0000;
  localparam MMIO_HI    = 16'h4000;
  localparam GROUP_GPIO = 4'h0;
  localparam GROUP_MUL  = 4'h1;
  localparam GROUP_CONV = 4'h2;

  wire is_dmem;
  wire is_mmio;
  wire sel_gpio;
  wire sel_mul;
  wire sel_conv;
  wire access;
  wire mapped;

  // Region selects: every field compared over its full width
  assign is_dmem  = (i_addr[31:16] == DMEM_HI);
  assign is_mmio  = (i_addr[31:16] == MMIO_HI) & (i_addr[15:12] == 4'h0);
  assign sel_gpio = is_mmio & (i_addr[11:8] == GROUP_GPIO);
  assign sel_mul  = is_mmio & (i_addr[11:8] == GROUP_MUL);
  assign sel_conv = is_mmio & (i_addr[11:8] == GROUP_CONV);

  // Local address slices (plain wires)
  assign o_dmem_addr = i_addr[11:2];
  assign o_gpio_off  = i_addr[7:2];
  assign o_mul_off   = i_addr[7:2];
  assign o_conv_off  = i_addr[7:2];

  // Strobes qualified by region
  assign o_dmem_we = i_we & is_dmem;
  assign o_gpio_we = i_we & sel_gpio;
  assign o_gpio_re = i_re & sel_gpio;
  assign o_mul_we  = i_we & sel_mul;
  assign o_mul_re  = i_re & sel_mul;
  assign o_conv_we = i_we & sel_conv;
  assign o_conv_re = i_re & sel_conv;

  // Read data select, 0 when no region is selected
  assign o_rdata = is_dmem  ? i_dmem_rdata :
                   sel_gpio ? i_gpio_rdata :
                   sel_mul  ? i_mul_rdata  :
                   sel_conv ? i_conv_rdata :
                              32'h0000_0000;

  // Testbench-only flags
  assign access = i_we | i_re;
  assign mapped = is_dmem
                | (sel_gpio & i_gpio_hit)
                | (sel_mul  & i_mul_hit)
                | (sel_conv & i_conv_hit);

  assign o_unmapped     = access & ~mapped;
  assign o_mmio_subword = access & is_mmio & (i_be != 4'b1111);

endmodule
