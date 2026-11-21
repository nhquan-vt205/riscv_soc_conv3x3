// ---------------------------------------------------------------------------
// Module   : alu
// Function : RV32I ALU. One fa_32 for ADD/SUB/SLT/SLTU (cin = alu_op[3] | alu_op[1]),
//            barrel_shift_32 for SLL/SRL/SRA. Unlisted alu_op codes give 0.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module alu (
  input  wire [31:0] i_op_a,
  input  wire [31:0] i_op_b,
  input  wire [3:0]  i_alu_op,
  output reg  [31:0] o_alu_data
);

  localparam OP_ADD  = 4'b0000;
  localparam OP_SUB  = 4'b1000;
  localparam OP_SLL  = 4'b0001;
  localparam OP_SLT  = 4'b0010;
  localparam OP_SLTU = 4'b0011;
  localparam OP_XOR  = 4'b0100;
  localparam OP_SRL  = 4'b0101;
  localparam OP_SRA  = 4'b1101;
  localparam OP_OR   = 4'b0110;
  localparam OP_AND  = 4'b0111;
  localparam OP_LUI  = 4'b1111;

  wire        cin;
  wire [31:0] s;
  wire        cout;
  wire        overflow;
  wire [31:0] shift_data;

  assign cin = i_alu_op[3] | i_alu_op[1];

  fa_32 adder (
    .a    (i_op_a),
    .b    (i_op_b),
    .cin  (cin),
    .s    (s),
    .cout (cout)
  );

  // Signed overflow of a - b (used by SLT)
  assign overflow = (i_op_a[31] ^ i_op_b[31]) & (i_op_a[31] ^ s[31]);

  barrel_shift_32 u_shift (
    .a       (i_op_a),
    .b       (i_op_b[4:0]),
    .sel     (i_alu_op),
    .a_shift (shift_data)
  );

  always @(*) begin
    o_alu_data = 32'h0000_0000;
    case (i_alu_op)
      OP_ADD, OP_SUB:         o_alu_data = s;
      OP_SLT:                 o_alu_data = {31'b0, s[31] ^ overflow};
      OP_SLTU:                o_alu_data = {31'b0, ~cout};
      OP_XOR:                 o_alu_data = (~i_op_a & i_op_b) | (i_op_a & ~i_op_b);
      OP_SLL, OP_SRL, OP_SRA: o_alu_data = shift_data;
      OP_OR:                  o_alu_data = i_op_a | i_op_b;
      OP_AND, OP_LUI:         o_alu_data = (i_op_a | {32{i_alu_op[3]}}) & i_op_b;
      default:                o_alu_data = 32'h0000_0000;
    endcase
  end

endmodule
