// ---------------------------------------------------------------------------
// Module   : BRC
// Function : Branch comparator: own fa_32 computes rs1 - rs2. i_br_un = 1 selects
//            the signed result (inverted name kept consistent with controlunit).
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module BRC (
  input  wire [31:0] i_rs1_data,
  input  wire [31:0] i_rs2_data,
  input  wire        i_br_un,
  output wire        o_br_less,
  output wire        o_br_equal
);

  wire [31:0] s;
  wire        cout;
  wire        overflow;
  wire        slt;
  wire        sltu;

  fa_32 adder (
    .a    (i_rs1_data),
    .b    (i_rs2_data),
    .cin  (1'b1),
    .s    (s),
    .cout (cout)
  );

  assign overflow   = (i_rs1_data[31] ^ i_rs2_data[31]) & (i_rs1_data[31] ^ s[31]);
  assign slt        = s[31] ^ overflow;
  assign sltu       = ~cout;
  assign o_br_equal = ~(|s);
  assign o_br_less  = i_br_un ? slt : sltu;

endmodule
