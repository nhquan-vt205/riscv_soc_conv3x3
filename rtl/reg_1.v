// ---------------------------------------------------------------------------
// Module   : reg_1
// Function : 1-bit flip-flop, rising edge, asynchronous active-high reset to 0.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module reg_1 (
  input  wire i_clk,
  input  wire i_reset,
  input  wire d,
  output reg  q
);

  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      q <= 1'b0;
    end else begin
      q <= d;
    end
  end

endmodule
