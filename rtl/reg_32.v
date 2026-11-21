// ---------------------------------------------------------------------------
// Module   : reg_32
// Function : 32-bit register built from 32 reg_1.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module reg_32 (
  input  wire        i_clk,
  input  wire        i_reset,
  input  wire [31:0] d,
  output wire [31:0] q
);

  genvar i;
  generate
    for (i = 0; i < 32; i = i + 1) begin : g_bit
      reg_1 u_bit (
        .i_clk   (i_clk),
        .i_reset (i_reset),
        .d       (d[i]),
        .q       (q[i])
      );
    end
  endgenerate

endmodule
