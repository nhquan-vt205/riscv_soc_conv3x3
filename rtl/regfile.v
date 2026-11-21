// ---------------------------------------------------------------------------
// Module   : regfile
// Function : 32 x 32-bit register file: x0 = 0, write at the rising edge with a
//            one-hot enable, two combinational read ports. reg_array is the
//            register contents probed by the testbench.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module regfile (
  input  wire        i_clk,
  input  wire        i_reset,
  input  wire [4:0]  i_rs1_addr,
  input  wire [4:0]  i_rs2_addr,
  input  wire [4:0]  i_rd_addr,
  input  wire [31:0] i_rd_data,
  input  wire        i_rd_wren,
  output wire [31:0] o_rs1_data,
  output wire [31:0] o_rs2_data
);

  wire [31:0]   wren;       // one-hot write enable per register
  wire [1023:0] reg_flat;   // register contents, word i = [32i+31:32i]
  wire [31:0]   reg_array [0:31];

  genvar i;
  generate
    for (i = 0; i < 32; i = i + 1) begin : g_view
      assign reg_array[i] = reg_flat[32*i +: 32];
    end
  endgenerate

  decoder5to32 u_dec (
    .en (i_rd_wren),
    .x  (i_rd_addr),
    .y  (wren)
  );

  reg_32x32 u_reg (
    .i_clk   (i_clk),
    .i_reset (i_reset),
    .wren    (wren),
    .d       (i_rd_data),
    .q       (reg_flat)
  );

  mux32_1 u_mux_rs1 (
    .x   (reg_flat),
    .sel (i_rs1_addr),
    .y   (o_rs1_data)
  );

  mux32_1 u_mux_rs2 (
    .x   (reg_flat),
    .sel (i_rs2_addr),
    .y   (o_rs2_data)
  );

endmodule
