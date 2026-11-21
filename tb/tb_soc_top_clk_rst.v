// ---------------------------------------------------------------------------
// Module   : tb_soc_top_clk_rst
// Role     : Clock/reset generator. clk period CLK_PERIOD (first rising edge
//            at CLK_PERIOD/2, never at time 0); rst_n active-low; clk_cnt =
//            rising edges since time 0, never reset (only driver).
// Ports    : drives clk, rst_n, clk_cnt.
// Timing   : reset asserted immediately (asynchronous), released at
//            posedge + #1 after RESET_CYCLES rising edges.
// Callers  : tb_soc_top.reset_dut (assert_reset / release_reset).
// Logs     : [RESET] at assert and at release.
// ---------------------------------------------------------------------------
module tb_soc_top_clk_rst #(
  parameter CLK_PERIOD   = 20,
  parameter RESET_CYCLES = 5
) (
  output reg        clk,
  output reg        rst_n,
  output reg [31:0] clk_cnt
);

  initial begin
    clk     = 1'b0;
    rst_n   = 1'b1;
    clk_cnt = 32'd0;
  end

  always #(CLK_PERIOD / 2) clk = ~clk;

  always @(posedge clk) begin
    clk_cnt <= clk_cnt + 32'd1;
  end

  task assert_reset;
    begin
      rst_n = 1'b0;
      tb_soc_top.u_log.info($time, "RESET", "i_rst_n = 0 (asserted)");
    end
  endtask

  task release_reset;
    begin
      repeat (RESET_CYCLES) @(posedge clk);
      #1;
      rst_n = 1'b1;
      tb_soc_top.u_log.info($time, "RESET", "i_rst_n = 1 (released)");
    end
  endtask

endmodule
