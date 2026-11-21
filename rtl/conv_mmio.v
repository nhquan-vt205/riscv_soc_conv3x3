// ---------------------------------------------------------------------------
// Module   : conv_mmio
// Function : CONV accelerator top (MMIO group 2, base 0x4000_0200).
//            Holds the register file, the local image memory (256 x u8),
//            kernel memory (9 x s8) and output memory (196 x s32), and
//            instantiates ctrl_status (u_cs) and conv_core (u_core).
//            Word offset i_off = addr[7:2]:
//              0 CONV_CTRL  (W: bit0 START, R: 0)   5 IMG_DATA (u8, auto-inc)
//              1 CONV_STATUS(R: bit0 BUSY, bit1 DONE) 6 KER_ADDR
//              2 IMG_WIDTH                           7 KER_DATA (s8, auto-inc)
//              3 IMG_HEIGHT                          8 OUT_ADDR
//              4 IMG_ADDR                            9 OUT_DATA (RO, auto-inc on read)
//            IMG_DATA / KER_DATA writes are ignored while BUSY or when the
//            pointer is out of range (no increment). OUT_DATA reads return 0
//            while BUSY or out of range (no increment). The read side effect
//            of OUT_DATA is qualified by i_re (CPU load). o_hit = (i_off <= 9).
//            Memories are plain register arrays without reset.
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md (10.5, 11.1, 12, REQ-REG-001..007, REQ-ERR-001, REQ-RESET-001)
// ---------------------------------------------------------------------------
module conv_mmio (
  input  wire        i_clk,
  input  wire        i_reset,   // active-high, asynchronous
  input  wire        i_we,      // CPU store to group 2
  input  wire        i_re,      // CPU load from group 2
  input  wire [5:0]  i_off,     // word offset addr[7:2]
  input  wire [31:0] i_wdata,
  output wire [31:0] o_rdata,
  output wire        o_hit
);

  localparam [5:0] OFF_CTRL     = 6'd0;
  localparam [5:0] OFF_STATUS   = 6'd1;
  localparam [5:0] OFF_WIDTH    = 6'd2;
  localparam [5:0] OFF_HEIGHT   = 6'd3;
  localparam [5:0] OFF_IMG_ADDR = 6'd4;
  localparam [5:0] OFF_IMG_DATA = 6'd5;
  localparam [5:0] OFF_KER_ADDR = 6'd6;
  localparam [5:0] OFF_KER_DATA = 6'd7;
  localparam [5:0] OFF_OUT_ADDR = 6'd8;
  localparam [5:0] OFF_OUT_DATA = 6'd9;

  localparam IMG_DEPTH = 256;
  localparam KER_DEPTH = 9;
  localparam OUT_DEPTH = 196;

  // Configuration / pointer registers
  reg  [31:0] width_q;
  reg  [31:0] height_q;
  reg  [31:0] img_addr_q;
  reg  [31:0] ker_addr_q;
  reg  [31:0] out_addr_q;

  // Local memories (no reset)
  reg  [7:0]  img_mem [0:IMG_DEPTH-1];
  reg  [7:0]  ker_mem [0:KER_DEPTH-1];
  reg  [31:0] out_mem [0:OUT_DEPTH-1];

  wire        busy;
  wire        done;
  wire [31:0] status;
  wire        start;
  wire        finish;

  wire        img_in_range;
  wire        ker_in_range;
  wire        out_in_range;
  wire        img_wr;
  wire        ker_wr;
  wire        out_rd;
  wire [7:0]  img_rd_pix;
  wire [7:0]  ker_rd_coef;
  wire [31:0] out_rd_data;

  wire [7:0]  core_img_idx;
  wire [7:0]  core_img_pix;
  wire [3:0]  core_ker_idx;
  wire [7:0]  core_ker_coef;
  wire        core_out_we;
  wire [7:0]  core_out_idx;
  wire [31:0] core_out_data;

  assign o_hit = (i_off <= OFF_OUT_DATA);

  // Pointer range checks over the full 32 bits
  assign img_in_range = (img_addr_q < IMG_DEPTH);
  assign ker_in_range = (ker_addr_q < KER_DEPTH);
  assign out_in_range = (out_addr_q < OUT_DEPTH);

  // Effective accesses
  assign img_wr = i_we & (i_off == OFF_IMG_DATA) & ~busy & img_in_range;
  assign ker_wr = i_we & (i_off == OFF_KER_DATA) & ~busy & ker_in_range;
  assign out_rd = i_re & (i_off == OFF_OUT_DATA) & ~busy & out_in_range;

  // START / BUSY / DONE
  ctrl_status u_cs (
    .i_clk        (i_clk),
    .i_reset      (i_reset),
    .i_ctrl_wr    (i_we & (i_off == OFF_CTRL)),
    .i_ctrl_start (i_wdata[0]),
    .i_finish     (finish),
    .o_start      (start),
    .o_busy       (busy),
    .o_done       (done),
    .o_status     (status)
  );

  // Loop-controlled convolution engine (one multiplier inside)
  conv_core u_core (
    .i_clk      (i_clk),
    .i_reset    (i_reset),
    .i_start    (start),
    .i_width    (width_q),
    .i_height   (height_q),
    .o_img_idx  (core_img_idx),
    .i_img_pix  (core_img_pix),
    .o_ker_idx  (core_ker_idx),
    .i_ker_coef (core_ker_coef),
    .o_out_we   (core_out_we),
    .o_out_idx  (core_out_idx),
    .o_out_data (core_out_data),
    .o_finish   (finish)
  );

  // Core read ports (indices are always in range while the core runs)
  assign core_img_pix  = img_mem[core_img_idx];
  assign core_ker_coef = (core_ker_idx < KER_DEPTH) ? ker_mem[core_ker_idx] : 8'h00;

  // Configuration and pointer registers
  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      width_q    <= 32'h0000_0000;
      height_q   <= 32'h0000_0000;
      img_addr_q <= 32'h0000_0000;
      ker_addr_q <= 32'h0000_0000;
      out_addr_q <= 32'h0000_0000;
    end else begin
      if (i_we & (i_off == OFF_WIDTH)) begin
        width_q <= i_wdata;
      end
      if (i_we & (i_off == OFF_HEIGHT)) begin
        height_q <= i_wdata;
      end
      if (i_we & (i_off == OFF_IMG_ADDR)) begin
        img_addr_q <= i_wdata;
      end else if (img_wr) begin
        img_addr_q <= img_addr_q + 32'd1;
      end
      if (i_we & (i_off == OFF_KER_ADDR)) begin
        ker_addr_q <= i_wdata;
      end else if (ker_wr) begin
        ker_addr_q <= ker_addr_q + 32'd1;
      end
      if (i_we & (i_off == OFF_OUT_ADDR)) begin
        out_addr_q <= i_wdata;
      end else if (out_rd) begin
        out_addr_q <= out_addr_q + 32'd1;
      end
    end
  end

  // Memory writes: CPU fills image / kernel, core fills output
  always @(posedge i_clk) begin
    if (img_wr) begin
      img_mem[img_addr_q[7:0]] <= i_wdata[7:0];
    end
    if (ker_wr) begin
      ker_mem[ker_addr_q[3:0]] <= i_wdata[7:0];
    end
    if (core_out_we) begin
      out_mem[core_out_idx] <= core_out_data;
    end
  end

  // CPU read data
  assign img_rd_pix  = img_in_range ? img_mem[img_addr_q[7:0]] : 8'h00;
  assign ker_rd_coef = ker_in_range ? ker_mem[ker_addr_q[3:0]] : 8'h00;
  assign out_rd_data = (~busy & out_in_range) ? out_mem[out_addr_q[7:0]] : 32'h0000_0000;

  assign o_rdata = (i_off == OFF_STATUS)   ? status                          :
                   (i_off == OFF_WIDTH)    ? width_q                         :
                   (i_off == OFF_HEIGHT)   ? height_q                        :
                   (i_off == OFF_IMG_ADDR) ? img_addr_q                      :
                   (i_off == OFF_IMG_DATA) ? {24'h000000, img_rd_pix}        :
                   (i_off == OFF_KER_ADDR) ? ker_addr_q                      :
                   (i_off == OFF_KER_DATA) ? {{24{ker_rd_coef[7]}}, ker_rd_coef} :
                   (i_off == OFF_OUT_ADDR) ? out_addr_q                      :
                   (i_off == OFF_OUT_DATA) ? out_rd_data                     :
                                             32'h0000_0000;

endmodule
