// ---------------------------------------------------------------------------
// Module   : mux32_1
// Function : 32-bit 32:1 multiplexer over a flat 1024-bit word array
//            (word i = x[32i+31:32i]), used for the register-file reads.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module mux32_1 (
  input  wire [1023:0] x,
  input  wire [4:0]    sel,
  output wire [31:0]   y
);

  assign y = x[{sel, 5'b0_0000} +: 32];

endmodule
