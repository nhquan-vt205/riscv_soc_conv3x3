// ---------------------------------------------------------------------------
// Module   : mul_core
// Function : The single hardware multiplier of Implementation C.
//            Two's-complement 16 x 16 -> 32-bit product built from 16
//            partial products (AND + shift) and a 4-level adder tree; no '*'
//            operator. Stage 1 registers the operands at i_start, stage 2
//            registers the product: o_done is a one-cycle pulse exactly two
//            cycles after i_start and o_result holds until the next product.
//            Accepts a new i_start in every cycle (results stay in order).
//            Signed meaning is handled by explicit sign extension; no signed
//            declarations are used.
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md (9, 10.3, REQ-FUNC-003, REQ-RTL-001)
// ---------------------------------------------------------------------------
module mul_core (
  input  wire        i_clk,
  input  wire        i_reset,   // active-high, asynchronous
  input  wire        i_start,   // one-cycle request; i_a, i_b valid in this cycle
  input  wire [15:0] i_a,       // two's-complement multiplicand
  input  wire [15:0] i_b,       // two's-complement multiplier
  output wire        o_done,    // one-cycle pulse, two cycles after i_start
  output wire [31:0] o_result   // two's-complement product
);

  // Stage 1: operand registers
  reg  [15:0] a_q;
  reg  [15:0] b_q;
  reg         valid_q;
  // Stage 2: product register
  reg  [31:0] result_q;
  reg         done_q;

  wire [31:0] a_ext;
  wire [31:0] pp0,  pp1,  pp2,  pp3,  pp4,  pp5,  pp6,  pp7;
  wire [31:0] pp8,  pp9,  pp10, pp11, pp12, pp13, pp14, pp15;
  wire [31:0] s1_0, s1_1, s1_2, s1_3, s1_4, s1_5, s1_6, s1_7;
  wire [31:0] s2_0, s2_1, s2_2, s2_3;
  wire [31:0] s3_0, s3_1;
  wire [31:0] prod;

  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      a_q     <= 16'h0000;
      b_q     <= 16'h0000;
      valid_q <= 1'b0;
    end else begin
      valid_q <= i_start;
      if (i_start) begin
        a_q <= i_a;
        b_q <= i_b;
      end
    end
  end

  // Partial products: b = -b15*2^15 + sum(b_i*2^i), so the last row is subtracted
  assign a_ext = {{16{a_q[15]}}, a_q};
  assign pp0   = {32{b_q[0]}}  & (a_ext << 0);
  assign pp1   = {32{b_q[1]}}  & (a_ext << 1);
  assign pp2   = {32{b_q[2]}}  & (a_ext << 2);
  assign pp3   = {32{b_q[3]}}  & (a_ext << 3);
  assign pp4   = {32{b_q[4]}}  & (a_ext << 4);
  assign pp5   = {32{b_q[5]}}  & (a_ext << 5);
  assign pp6   = {32{b_q[6]}}  & (a_ext << 6);
  assign pp7   = {32{b_q[7]}}  & (a_ext << 7);
  assign pp8   = {32{b_q[8]}}  & (a_ext << 8);
  assign pp9   = {32{b_q[9]}}  & (a_ext << 9);
  assign pp10  = {32{b_q[10]}} & (a_ext << 10);
  assign pp11  = {32{b_q[11]}} & (a_ext << 11);
  assign pp12  = {32{b_q[12]}} & (a_ext << 12);
  assign pp13  = {32{b_q[13]}} & (a_ext << 13);
  assign pp14  = {32{b_q[14]}} & (a_ext << 14);
  assign pp15  = {32{b_q[15]}} & (a_ext << 15);

  // Adder tree, 4 levels: 8 -> 4 -> 2 -> 1 (modulo 2^32, exact for 16 x 16)
  assign s1_0 = pp0  + pp1;
  assign s1_1 = pp2  + pp3;
  assign s1_2 = pp4  + pp5;
  assign s1_3 = pp6  + pp7;
  assign s1_4 = pp8  + pp9;
  assign s1_5 = pp10 + pp11;
  assign s1_6 = pp12 + pp13;
  assign s1_7 = pp14 - pp15;
  assign s2_0 = s1_0 + s1_1;
  assign s2_1 = s1_2 + s1_3;
  assign s2_2 = s1_4 + s1_5;
  assign s2_3 = s1_6 + s1_7;
  assign s3_0 = s2_0 + s2_1;
  assign s3_1 = s2_2 + s2_3;
  assign prod = s3_0 + s3_1;

  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      result_q <= 32'h0000_0000;
      done_q   <= 1'b0;
    end else begin
      done_q <= valid_q;
      if (valid_q) begin
        result_q <= prod;
      end
    end
  end

  assign o_done   = done_q;
  assign o_result = result_q;

endmodule
