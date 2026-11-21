// ---------------------------------------------------------------------------
// Module   : rev_32
// Function : Bit-order reversal of a 32-bit word when en = 1.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module rev_32 (
  input  wire [31:0] a,
  input  wire        en,
  output wire [31:0] a_rev
);

  wire [31:0] a_r;

  genvar i;
  generate
    for (i = 0; i < 32; i = i + 1) begin : g_bit
      assign a_r[i] = a[31-i];
    end
  endgenerate

  assign a_rev = en ? a_r : a;

endmodule
