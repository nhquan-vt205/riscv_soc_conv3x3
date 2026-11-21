// ---------------------------------------------------------------------------
// Module   : tb_soc_top_mon
// Role     : Monitor. Samples the DUT outputs at every falling edge (s_*) and
//            the decoder check flags (u_dut.u_dec.o_unmapped/o_mmio_subword,
//            read hierarchically as the specification IF-006 requires).
//            Also observes the internal data bus (soc_top has no bus pins) to
//            detect the comparison loop of program C: the program reads C[i]
//            and then GOLDEN[i], and one complete pair of reads at the same
//            index produces one pixel sample (s_pix_vld for one sample).
//            s_halt = 1 when the PC has not changed for HALT_SAMPLES samples
//            (program end: jal x0, .).
// Ports    : clk, rst_n, DUT outputs, decoder flags, data bus; drives s_led,
//            s_pc, s_insn_vld, s_unmapped, s_mmio_subword, s_time, s_halt and
//            the pixel sample outputs (only driver).
// Logs     : [OBSERVE] o_led: old -> new (outside reset).
// ---------------------------------------------------------------------------
module tb_soc_top_mon #(
  parameter HALT_SAMPLES = 4
) (
  input  wire        clk,
  input  wire        rst_n,
  input  wire [31:0] led,
  input  wire [31:0] pc,
  input  wire        insn_vld,
  input  wire        unmapped,
  input  wire        mmio_subword,
  input  wire [31:0] bus_addr,
  input  wire        bus_re,
  input  wire [31:0] bus_rdata,
  output reg  [31:0] s_led,
  output reg  [31:0] s_pc,
  output reg         s_insn_vld,
  output reg         s_unmapped,
  output reg         s_mmio_subword,
  output reg  [63:0] s_time,
  output reg         s_halt,
  output reg         s_pix_vld,
  output reg  [31:0] s_pix_idx,
  output reg  [31:0] s_pix_c,
  output reg  [31:0] s_pix_golden
);

  // Fixed C and GOLDEN ranges of the DMEM layout (same as Implementation A)
  localparam ADDR_C          = 32'h0000_0120;
  localparam ADDR_C_END      = 32'h0000_042F;
  localparam ADDR_GOLDEN     = 32'h0000_0430;
  localparam ADDR_GOLDEN_END = 32'h0000_073F;

  integer         same_pc_cnt;
  reg     [31:0]  pix_idx;    // index of the C element read last
  reg     [31:0]  pix_c;      // its value
  reg             pix_open;   // C read seen, waiting for GOLDEN read
  reg [8*320-1:0] text;

  initial begin
    s_led          = 32'h0000_0000;
    s_pc           = 32'h0000_0000;
    s_insn_vld     = 1'b0;
    s_unmapped     = 1'b0;
    s_mmio_subword = 1'b0;
    s_time         = 64'd0;
    s_halt         = 1'b0;
    s_pix_vld      = 1'b0;
    s_pix_idx      = 32'h0000_0000;
    s_pix_c        = 32'h0000_0000;
    s_pix_golden   = 32'h0000_0000;
    same_pc_cnt    = 0;
    pix_idx        = 32'h0000_0000;
    pix_c          = 32'h0000_0000;
    pix_open       = 1'b0;
  end

  // The X -> 0 initialization of clk at time 0 is not a sample point
  always @(negedge clk) begin
    if ($time > 0) begin
      if ((rst_n === 1'b1) && (led !== s_led)) begin
        $sformat(text, "o_led: 0x%h -> 0x%h", s_led, led);
        tb_soc_top.u_log.info($time, "OBSERVE", text);
      end
      if (!rst_n) begin
        same_pc_cnt = 0;
      end else if (pc === s_pc) begin
        same_pc_cnt = same_pc_cnt + 1;
      end else begin
        same_pc_cnt = 0;
      end
      s_led          = led;
      s_pc           = pc;
      s_insn_vld     = insn_vld;
      s_unmapped     = unmapped;
      s_mmio_subword = mmio_subword;
      s_time         = $time;
      s_halt         = (same_pc_cnt >= HALT_SAMPLES);
      // Comparison loop: read of C[i] followed by read of GOLDEN[i]
      s_pix_vld = 1'b0;
      if ((rst_n === 1'b1) && (bus_re === 1'b1)) begin
        if ((bus_addr >= ADDR_C) && (bus_addr <= ADDR_C_END)) begin
          pix_idx  = (bus_addr - ADDR_C) >> 2;
          pix_c    = bus_rdata;
          pix_open = 1'b1;
        end else if ((bus_addr >= ADDR_GOLDEN) && (bus_addr <= ADDR_GOLDEN_END)
                     && pix_open && (((bus_addr - ADDR_GOLDEN) >> 2) === pix_idx)) begin
          s_pix_idx    = pix_idx;
          s_pix_c      = pix_c;
          s_pix_golden = bus_rdata;
          s_pix_vld    = 1'b1;
          pix_open     = 1'b0;
        end
      end
    end
  end

endmodule
