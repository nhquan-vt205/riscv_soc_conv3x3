// ---------------------------------------------------------------------------
// Module   : fa_32
// Function : 32-bit ripple adder/subtractor from 32 fa_1. cin = 0: s = a + b;
//            cin = 1: s = a - b (b inverted, carry-in 1), cout = 1 when no
//            borrow. Carry out of bit 31 is the only overflow information.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module fa_32 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire        cin,
  output wire [31:0] s,
  output wire        cout
);

  wire [31:0] by;     // b conditionally inverted by cin
  wire [32:0] carry;  // carry chain, carry[0] = cin

  assign carry[0] = cin;

  genvar i;
  generate
    for (i = 0; i < 32; i = i + 1) begin : g_bit
      assign by[i] = (~b[i] & cin) | (b[i] & ~cin);
      fa_1 u_fa (
        .a    (a[i]),
        .b    (by[i]),
        .cin  (carry[i]),
        .s    (s[i]),
        .cout (carry[i+1])
      );
    end
  endgenerate

  assign cout = carry[32];

endmodule
