// ---------------------------------------------------------------------------
// Module   : mux4to1
// Function : 32-bit 4:1 multiplexer (write-back select).
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module mux4to1 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire [31:0] c,
  input  wire [31:0] d,
  input  wire [1:0]  sel,
  output wire [31:0] y
);

  wire [31:0] lo_sel;
  wire [31:0] hi_sel;

  assign lo_sel = sel[0] ? b : a;
  assign hi_sel = sel[0] ? d : c;
  assign y      = sel[1] ? hi_sel : lo_sel;

endmodule
