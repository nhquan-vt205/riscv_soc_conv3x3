// ---------------------------------------------------------------------------
// Module   : tb_soc_top_acc
// Role     : Accelerator monitor / checker of Implementation C. Samples the
//            CONV slot (g_conv.u_conv, read hierarchically through the ports
//            wired in tb_soc_top) at every falling edge and measures:
//              - START pulses accepted by u_cs
//              - BUSY samples and compute latency (START cycle -> first
//                cycle DONE = 1)
//              - products requested from the single multiplier (u_mul.i_start)
//              - output-memory writes (u_core.o_out_we)
//              - CPU <-> accelerator MMIO accesses (CONV group loads/stores),
//                counted without and with the STATUS polls
//              - end-to-end accelerator window: first to last CONV access
//            Per-sample protocol checks: BUSY and DONE never both 1; the
//            multiplier and the output write are used only while BUSY.
//            final_check compares the counts with the closed-form values of
//            the specification (N = (H-2)*(W-2)):
//              starts = 1, products = 9N, writes = N, BUSY = 28N+1,
//              compute latency = 28N+2, accesses = 3 + H*W + 1 + 9 + 1 + 1 + N
// Ports    : clk, rst_n, CONV slot signals (read only).
// Callers  : tb_soc_top.run_to_halt (final_check).
// ---------------------------------------------------------------------------
module tb_soc_top_acc #(
  parameter CHK_DLY = 1
) (
  input wire        clk,
  input wire        rst_n,
  input wire [31:0] clk_cnt,
  input wire        conv_we,     // u_dut.conv_we
  input wire        conv_re,     // u_dut.conv_re
  input wire [5:0]  conv_off,    // u_dut.conv_off
  input wire        cs_start,    // u_cs.o_start
  input wire        cs_busy,     // u_cs.o_busy
  input wire        cs_done,     // u_cs.o_done
  input wire        mul_start,   // u_core.u_mul.i_start
  input wire        out_we       // u_core.o_out_we
);

  localparam OFF_STATUS = 6'd1;

  integer n_start;
  integer n_busy;
  integer n_mul;
  integer n_out;
  integer n_access;      // CONV accesses without STATUS polls
  integer n_poll;        // STATUS reads
  integer t_start;       // clk_cnt of the START cycle
  integer t_done;        // clk_cnt of the first cycle with DONE = 1
  integer t_first;       // clk_cnt of the first CONV access
  integer t_last;        // clk_cnt of the last CONV access
  reg     prot_err;
  reg     done_seen;
  reg [8*320-1:0] text;

  task init;
    begin
      n_start   = 0;
      n_busy    = 0;
      n_mul     = 0;
      n_out     = 0;
      n_access  = 0;
      n_poll    = 0;
      t_start   = -1;
      t_done    = -1;
      t_first   = -1;
      t_last    = -1;
      prot_err  = 1'b0;
      done_seen = 1'b0;
    end
  endtask

  initial begin
    init;
  end

  always @(negedge clk) begin
    if (($time > 0) && (rst_n === 1'b1)) begin
      if (cs_start === 1'b1) begin
        n_start = n_start + 1;
        t_start = clk_cnt;
        done_seen = 1'b0;
        tb_soc_top.u_log.info($time, "CONV", "START accepted (BUSY next cycle)");
      end
      if (cs_busy === 1'b1) begin
        n_busy = n_busy + 1;
      end
      if ((cs_done === 1'b1) && !done_seen && (t_start >= 0)) begin
        done_seen = 1'b1;
        t_done    = clk_cnt;
        $sformat(text, "DONE = 1, compute latency %0d cycles", t_done - t_start);
        tb_soc_top.u_log.info($time, "CONV", text);
      end
      if (mul_start === 1'b1) begin
        n_mul = n_mul + 1;
      end
      if (out_we === 1'b1) begin
        n_out = n_out + 1;
      end
      if ((conv_we === 1'b1) || (conv_re === 1'b1)) begin
        if ((conv_re === 1'b1) && (conv_off === OFF_STATUS)) begin
          n_poll = n_poll + 1;
        end else begin
          n_access = n_access + 1;
        end
        if (t_first < 0) begin
          t_first = clk_cnt;
        end
        t_last = clk_cnt;
      end
      // Protocol checks (first violation of each kind is enough)
      #CHK_DLY;
      if (!prot_err && (cs_busy === 1'b1) && (cs_done === 1'b1)) begin
        prot_err = 1'b1;
        tb_soc_top.u_log.error_msg($time, "PROTOCOL ERROR", "CONV BUSY and DONE both 1");
      end
      if (!prot_err && (cs_busy !== 1'b1) && ((mul_start === 1'b1) || (out_we === 1'b1))) begin
        prot_err = 1'b1;
        tb_soc_top.u_log.error_msg($time, "PROTOCOL ERROR", "multiplier / output write used while not BUSY");
      end
    end
  end

  task final_check(input [63:0] t);
    integer h;
    integer w;
    integer n;
    begin
      h = tb_soc_top.u_model.exp_h;
      w = tb_soc_top.u_model.exp_w;
      n = tb_soc_top.u_model.exp_n;
      tb_soc_top.u_log.check(t, "CHECK", "CONV START pulses accepted", 1, n_start);
      tb_soc_top.u_log.check(t, "CHECK", "products by the single multiplier (9N)", 9 * n, n_mul);
      tb_soc_top.u_log.check(t, "CHECK", "output memory writes (N)", n, n_out);
      tb_soc_top.u_log.check(t, "CHECK", "BUSY cycles (28N+1)", 28 * n + 1, n_busy);
      tb_soc_top.u_log.check(t, "CHECK", "compute latency START->DONE (28N+2)", 28 * n + 2,
                             (t_done >= 0) ? (t_done - t_start) : -1);
      tb_soc_top.u_log.check(t, "CHECK", "CPU-HW accesses w/o polls (3+HW+12+N)",
                             3 + h * w + 1 + 9 + 1 + 1 + n, n_access);
      $sformat(text, "N=%0d products=%0d BUSY=%0d compute_latency=%0d accesses=%0d polls=%0d accesses+polls=%0d end_to_end=%0d (first..last CONV access) multipliers=1",
               n, n_mul, n_busy, (t_done >= 0) ? (t_done - t_start) : -1, n_access, n_poll,
               n_access + n_poll, t_last - t_first + 1);
      tb_soc_top.u_log.info(t, "METRIC", text);
    end
  endtask

endmodule
