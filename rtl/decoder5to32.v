// ---------------------------------------------------------------------------
// Module   : decoder5to32
// Function : 5-to-32 one-hot decoder with enable: y[i] = en & (x == i).
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module decoder5to32 (
  input  wire        en,
  input  wire [4:0]  x,
  output wire [31:0] y
);

  genvar i;
  generate
    for (i = 0; i < 32; i = i + 1) begin : g_out
      localparam [4:0] IDX = i;
      assign y[i] = en & (x == IDX);
    end
  endgenerate

endmodule
