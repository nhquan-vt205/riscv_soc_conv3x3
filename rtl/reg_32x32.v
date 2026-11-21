// ---------------------------------------------------------------------------
// Module   : reg_32x32
// Function : 32 x 32-bit register array, flat output (word i = q[32i+31:32i]).
//            Word 0 is hard-wired to 0; words 1..31 load wren[i] ? d : q[i].
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module reg_32x32 (
  input  wire          i_clk,
  input  wire          i_reset,
  input  wire [31:0]   wren,
  input  wire [31:0]   d,
  output wire [1023:0] q
);

  assign q[31:0] = 32'h0000_0000;

  genvar i;
  generate
    for (i = 1; i < 32; i = i + 1) begin : g_reg
      wire [31:0] d_in;  // next value of register i
      assign d_in = (q[32*i +: 32] & {32{~wren[i]}}) | (d & {32{wren[i]}});
      reg_32 u_reg (
        .i_clk   (i_clk),
        .i_reset (i_reset),
        .d       (d_in),
        .q       (q[32*i +: 32])
      );
    end
  endgenerate

endmodule
