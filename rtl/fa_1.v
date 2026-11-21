// ---------------------------------------------------------------------------
// Module   : fa_1
// Function : 1-bit full adder, sum written in sum-of-products form.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module fa_1 (
  input  wire a,
  input  wire b,
  input  wire cin,
  output wire s,
  output wire cout
);

  assign s    = (~a & ~b & cin) | (~a & b & ~cin) | (a & ~b & ~cin) | (a & b & cin);
  assign cout = (a & b) | (a & cin) | (b & cin);

endmodule
