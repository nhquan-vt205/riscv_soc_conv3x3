// ---------------------------------------------------------------------------
// Module   : shift_1
// Function : Right shift by 1 when en = 1; fill enters at the MSB.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module shift_1 (
  input  wire [31:0] a,
  input  wire        en,
  input  wire        fill,
  output wire [31:0] a_shift
);

  assign a_shift = en ? {fill, a[31:1]} : a;

endmodule
