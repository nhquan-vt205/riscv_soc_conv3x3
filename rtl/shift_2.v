// ---------------------------------------------------------------------------
// Module   : shift_2
// Function : Right shift by 2 when en = 1: two shift_1 stages with the same en.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module shift_2 (
  input  wire [31:0] a,
  input  wire        en,
  input  wire        fill,
  output wire [31:0] a_shift
);

  wire [31:0] a_mid;

  shift_1 u_stage0 (
    .a       (a),
    .en      (en),
    .fill    (fill),
    .a_shift (a_mid)
  );

  shift_1 u_stage1 (
    .a       (a_mid),
    .en      (en),
    .fill    (fill),
    .a_shift (a_shift)
  );

endmodule
