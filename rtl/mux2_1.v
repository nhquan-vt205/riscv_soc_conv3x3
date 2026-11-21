// ---------------------------------------------------------------------------
// Module   : mux2_1
// Function : 32-bit 2:1 multiplexer, c = sel ? b : a.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module mux2_1 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire        sel,
  output wire [31:0] c
);

  assign c = sel ? b : a;

endmodule
