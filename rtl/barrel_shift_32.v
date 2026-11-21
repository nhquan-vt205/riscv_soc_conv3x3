// ---------------------------------------------------------------------------
// Module   : barrel_shift_32
// Function : 32-bit shifter for SLL/SRL/SRA using only right-shift stages.
//            SLL = reverse, shift right, reverse. sel = alu_op:
//            sel[2] = 1 shift right, sel[3] = 1 arithmetic (fill = a[31]).
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module barrel_shift_32 (
  input  wire [31:0] a,
  input  wire [4:0]  b,
  input  wire [3:0]  sel,
  output wire [31:0] a_shift
);

  wire        dir_right;  // 1 = right shift, 0 = left shift (SLL)
  wire        arith;      // 1 = SRA
  wire        fill;       // bit shifted in at the MSB
  wire [31:0] a_rev;
  wire [31:0] a_s1;
  wire [31:0] a_s2;
  wire [31:0] a_s4;
  wire [31:0] a_s8;
  wire [31:0] a_s16;

  assign dir_right = sel[2];
  assign arith     = sel[3];
  assign fill      = arith & a[31];

  // Reverse the input for a left shift
  rev_32 u_rev_in (
    .a     (a),
    .en    (~dir_right),
    .a_rev (a_rev)
  );

  // Five right-shift stages: 1, 2, 4, 8, 16
  shift_1 u_s1 (
    .a       (a_rev),
    .en      (b[0]),
    .fill    (fill),
    .a_shift (a_s1)
  );

  shift_2 u_s2 (
    .a       (a_s1),
    .en      (b[1]),
    .fill    (fill),
    .a_shift (a_s2)
  );

  shift_4 u_s4 (
    .a       (a_s2),
    .en      (b[2]),
    .fill    (fill),
    .a_shift (a_s4)
  );

  shift_8 u_s8 (
    .a       (a_s4),
    .en      (b[3]),
    .fill    (fill),
    .a_shift (a_s8)
  );

  shift_16 u_s16 (
    .a       (a_s8),
    .en      (b[4]),
    .fill    (fill),
    .a_shift (a_s16)
  );

  // Reverse back for a left shift
  rev_32 u_rev_out (
    .a     (a_s16),
    .en    (~dir_right),
    .a_rev (a_shift)
  );

endmodule
