// ---------------------------------------------------------------------------
// Module   : tb_conv_mmio_chk
// Role     : Checker. At every falling edge + CHK_DLY (outside reset):
//            - write access: one [WRITE <REG>] event line (not counted)
//            - read access : one [READ <REG>] check line, o_rdata against
//                            u_model.exp_read (counted)
//            - no access   : o_rdata watched against u_model.exp_read of the
//                            addressed offset (CONV_STATUS when idle), so
//                            BUSY / DONE timing is compared in every cycle;
//                            first mismatch -> [WATCH] FAIL, closed by
//                            [WATCH END]
//            - every sample: o_hit watched against u_model.exp_hit
//            The model state is the one before the rising edge that commits
//            the sampled access.
// Ports    : clk, rst_n, monitor samples.
// Callers  : tb_conv_mmio sequence tasks (sync).
// ---------------------------------------------------------------------------
module tb_conv_mmio_chk #(
  parameter CHK_DLY = 1
) (
  input wire        clk,
  input wire        rst_n,
  input wire        s_we,
  input wire        s_re,
  input wire [5:0]  s_off,
  input wire [31:0] s_wdata,
  input wire [31:0] s_rdata,
  input wire        s_hit,
  input wire [63:0] s_time
);

  reg             rd_watch;   // o_rdata mismatch episode open
  reg             hit_watch;  // o_hit mismatch episode open
  integer         rd_cnt;
  integer         hit_cnt;
  reg [31:0]      exp_val;
  reg             exp_h;
  reg [8*16-1:0]  tag;
  reg [8*64-1:0]  text;
  reg [8*320-1:0] line;

  initial begin
    rd_watch  = 1'b0;
    hit_watch = 1'b0;
    rd_cnt    = 0;
    hit_cnt   = 0;
  end

  always @(negedge clk) begin
    #CHK_DLY;
    if (($time > CHK_DLY) && (rst_n === 1'b1)) begin
      exp_val = tb_conv_mmio.u_model.exp_read(s_off);
      exp_h   = tb_conv_mmio.u_model.exp_hit(s_off);
      if (s_we === 1'b1) begin
        $sformat(tag, "WRITE %0s", tb_conv_mmio.reg_name(s_off));
        $sformat(line, "off: %0d data: 0x%h OK", s_off, s_wdata);
        tb_conv_mmio.u_log.info(s_time, tag, line);
      end else if (s_re === 1'b1) begin
        $sformat(tag, "READ %0s", tb_conv_mmio.reg_name(s_off));
        $sformat(text, "off: %0d", s_off);
        tb_conv_mmio.u_log.check(s_time, tag, text, exp_val, s_rdata);
      end else begin
        if (s_rdata !== exp_val) begin
          rd_cnt = rd_cnt + 1;
          if (!rd_watch) begin
            rd_watch = 1'b1;
            $sformat(text, "o_rdata (no access, off %0d %0s)", s_off, tb_conv_mmio.reg_name(s_off));
            tb_conv_mmio.u_log.check(s_time, "WATCH", text, exp_val, s_rdata);
          end
        end else if (rd_watch) begin
          rd_watch = 1'b0;
          $sformat(line, "o_rdata: %0d mismatching sample(s), matches the model again", rd_cnt);
          tb_conv_mmio.u_log.info(s_time, "WATCH END", line);
          rd_cnt = 0;
        end
      end
      if (s_hit !== exp_h) begin
        hit_cnt = hit_cnt + 1;
        if (!hit_watch) begin
          hit_watch = 1'b1;
          $sformat(text, "o_hit (off %0d)", s_off);
          tb_conv_mmio.u_log.check(s_time, "WATCH", text, exp_h, s_hit);
        end
      end else if (hit_watch) begin
        hit_watch = 1'b0;
        $sformat(line, "o_hit: %0d mismatching sample(s), matches the model again", hit_cnt);
        tb_conv_mmio.u_log.info(s_time, "WATCH END", line);
        hit_cnt = 0;
      end
    end
  end

  // Returns after the checker processed the sample of the current cycle
  task sync;
    begin
      @(negedge clk);
      #(CHK_DLY + 1);
    end
  endtask

endmodule
