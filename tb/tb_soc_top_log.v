// ---------------------------------------------------------------------------
// Module   : tb_soc_top_log
// Role     : Logger / result collector of tb_soc_top. Formats every log line
//            with the prefix [t=<ns> ns clk=<n>] and owns pass_count and
//            fail_count (only this module changes them).
// Ports    : clk_cnt (from u_clk_rst) - read only.
// Callers  : tc (item/sub1/goal), u_clk_rst, u_drv, u_mon, u_chk, top tasks.
// ---------------------------------------------------------------------------
module tb_soc_top_log (
  input wire [31:0] clk_cnt
);

  integer pass_count;
  integer fail_count;

  initial begin
    pass_count = 0;
    fail_count = 0;
  end

  task init;
    begin
      pass_count = 0;
      fail_count = 0;
    end
  endtask

  task item(input [8*64-1:0] name);
    begin
      $display("[ITEM] %0s", name);
    end
  endtask

  task sub1(input [8*64-1:0] name);
    begin
      $display("  [SUBITEM1] %0s", name);
    end
  endtask

  task goal(input [8*96-1:0] text);
    begin
      $display("    [GOAL] %0s", text);
    end
  endtask

  // Event line, not counted
  task info(input [63:0] t, input [8*16-1:0] tag, input [8*320-1:0] text);
    begin
      $display("[t=%0d ns clk=%0d] [%0s] %0s", t, clk_cnt, tag, text);
    end
  endtask

  // Check line, counted once (values printed as signed decimal and hex)
  task check(input [63:0] t, input [8*16-1:0] tag, input [8*64-1:0] text,
             input [31:0] exp_val, input [31:0] act_val);
    begin
      if (act_val === exp_val) begin
        pass_count = pass_count + 1;
        $display("[t=%0d ns clk=%0d] [%0s] %0s expected: %0d (0x%h) actual: %0d (0x%h) PASS",
                 t, clk_cnt, tag, text, $signed(exp_val), exp_val, $signed(act_val), act_val);
      end else begin
        fail_count = fail_count + 1;
        $display("[t=%0d ns clk=%0d] [%0s] %0s expected: %0d (0x%h) actual: %0d (0x%h) FAIL",
                 t, clk_cnt, tag, text, $signed(exp_val), exp_val, $signed(act_val), act_val);
      end
    end
  endtask

  // One comparison of a C element against GOLDEN, as the CPU performs it.
  // A matching element ends in OK (event, not counted); a wrong one ends in
  // FAIL and carries the value the model expects.
  task pixel(input [63:0] t, input [31:0] idx, input [31:0] row, input [31:0] col,
             input [31:0] c_val, input [31:0] g_val, input [31:0] exp_val, input ok);
    begin
      if (ok) begin
        $display("[t=%0d ns clk=%0d] [PIXEL %0d] row=%0d col=%0d C=%0d GOLDEN=%0d OK",
                 t, clk_cnt, idx, row, col, $signed(c_val), $signed(g_val));
      end else begin
        fail_count = fail_count + 1;
        $display("[t=%0d ns clk=%0d] [PIXEL %0d] row=%0d col=%0d C=%0d GOLDEN=%0d FAIL (model expects %0d)",
                 t, clk_cnt, idx, row, col, $signed(c_val), $signed(g_val), $signed(exp_val));
      end
    end
  endtask

  // Non-comparison failure (TIMEOUT, PROTOCOL ERROR), counted as FAIL
  task error_msg(input [63:0] t, input [8*16-1:0] tag, input [8*320-1:0] text);
    begin
      fail_count = fail_count + 1;
      $display("[t=%0d ns clk=%0d] [%0s] %0s", t, clk_cnt, tag, text);
    end
  endtask

  task summary;
    begin
      $display("[SUMMARY] PASS=%0d FAIL=%0d", pass_count, fail_count);
      if ((fail_count == 0) && (pass_count > 0)) begin
        $display("Test_result: PASSED");
      end else begin
        $display("Test_result: FAILED");
      end
    end
  endtask

endmodule
