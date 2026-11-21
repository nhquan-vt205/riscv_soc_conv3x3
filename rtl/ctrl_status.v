// ---------------------------------------------------------------------------
// Module   : ctrl_status
// Function : START / BUSY / DONE pair of CONV_CTRL / CONV_STATUS. A software
//            write of CONV_CTRL.START = 1 while not BUSY becomes a one-cycle
//            combinational pulse o_start (same cycle as the sw instruction).
//            BUSY is set by o_start and cleared by the core finish pulse,
//            which also sets the sticky DONE flag. DONE is cleared by the
//            next accepted START. BUSY and DONE are never 1 together.
//            State is two flip-flops {DONE, BUSY}.
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md (10.1, 11.1, REQ-REG-002, REQ-REG-003)
// ---------------------------------------------------------------------------
module ctrl_status (
  input  wire        i_clk,
  input  wire        i_reset,       // active-high, asynchronous
  input  wire        i_ctrl_wr,     // write strobe of CONV_CTRL
  input  wire        i_ctrl_start,  // write data bit 0 (START)
  input  wire        i_finish,      // one-cycle finish pulse from the core
  output wire        o_start,       // one-cycle START pulse to the core
  output wire        o_busy,
  output wire        o_done,
  output wire [31:0] o_status       // CONV_STATUS read value {30'b0, DONE, BUSY}
);

  reg busy_q;
  reg done_q;

  // START accepted only when idle; a START while BUSY is ignored
  assign o_start = i_ctrl_wr & i_ctrl_start & ~busy_q;

  // BUSY / DONE flags
  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      busy_q <= 1'b0;
      done_q <= 1'b0;
    end else if (o_start) begin
      busy_q <= 1'b1;
      done_q <= 1'b0;
    end else if (i_finish & busy_q) begin
      busy_q <= 1'b0;
      done_q <= 1'b1;
    end
  end

  assign o_busy   = busy_q;
  assign o_done   = done_q;
  assign o_status = {30'h0000_0000, done_q, busy_q};

endmodule
