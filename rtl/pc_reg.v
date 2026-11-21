// ---------------------------------------------------------------------------
// Module   : pc_reg
// Function : PC register and next-PC select: pc_next = pc_sel ? {alu[31:1], 0}
//            : pc_four. Rising edge, asynchronous active-high reset to 0.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module pc_reg (
  input  wire        i_clk,
  input  wire        i_reset,
  input  wire        pc_sel,
  input  wire [31:0] i_alu_data,
  input  wire [31:0] pc_four,
  output reg  [31:0] o_pc,
  output wire [31:0] pc_next
);

  mux2_1 u_mux_pc (
    .a   (pc_four),
    .b   ({i_alu_data[31:1], 1'b0}),
    .sel (pc_sel),
    .c   (pc_next)
  );

  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      o_pc <= 32'h0000_0000;
    end else begin
      o_pc <= pc_next;
    end
  end

endmodule
