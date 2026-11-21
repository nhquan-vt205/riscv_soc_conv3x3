// ---------------------------------------------------------------------------
// Module   : tb_soc_top_model
// Role     : Golden reference model of program C on soc_top, written from
//            doc/spec/riscv_soc_conv3x3_design_spec.md (same as Implementation A):
//              C[r][c] = sum_{i,j=0..2} K[i][j] * IMG[r+i][c+j]
//              (valid, stride 1, IMG u8, K s8, C s32, row stride W-2);
//              status = PASS (1) if every C element equals GOLDEN of the
//              input image, else FAIL (0); LED_OUT = status at the end;
//              H, W, IMG, K and GOLDEN are never modified.
//            Input = the DMEM image applied as stimulus (load task); it never
//            reads DUT outputs or DUT state.
// Ports    : none (transaction-level model).
// Callers  : tb_soc_top.run_program (load), u_chk (reads exp_* arrays).
// ---------------------------------------------------------------------------
module tb_soc_top_model;

  localparam ADDR_IMG    = 'h010;
  localparam ADDR_K      = 'h110;
  localparam ADDR_C      = 'h120;
  localparam ADDR_GOLDEN = 'h430;

  reg  [31:0] in_mem [0:1023];   // applied DMEM image (stimulus)
  reg  [31:0] exp_mem [0:1023];  // expected DMEM after the program
  integer     exp_h;
  integer     exp_w;
  integer     exp_n;             // number of C elements
  integer     exp_first_mismatch; // first C != GOLDEN, -1 if none
  integer     exp_cmp_count;     // comparisons the program must perform
  reg  [31:0] exp_status;
  reg  [31:0] exp_led;

  function [7:0] mem_byte(input integer addr);
    reg [31:0] word;
    begin
      word     = in_mem[addr / 4];
      mem_byte = word[8 * (addr % 4) +: 8];
    end
  endfunction

  task load(input [8*256-1:0] file);
    integer r;
    integer c;
    integer i;
    integer j;
    integer acc;
    integer pix;
    integer coef;
    integer idx;
    begin
      $readmemh(file, in_mem);
      for (idx = 0; idx < 1024; idx = idx + 1) begin
        exp_mem[idx] = in_mem[idx];
      end
      exp_h = in_mem[0];
      exp_w = in_mem[1];
      exp_n = (exp_h - 2) * (exp_w - 2);
      // Expected C of every output element
      for (r = 0; r < exp_h - 2; r = r + 1) begin
        for (c = 0; c < exp_w - 2; c = c + 1) begin
          acc = 0;
          for (i = 0; i < 3; i = i + 1) begin
            for (j = 0; j < 3; j = j + 1) begin
              pix  = mem_byte(ADDR_IMG + (r + i) * exp_w + (c + j));
              coef = $signed(mem_byte(ADDR_K + 3 * i + j));
              acc  = acc + coef * pix;
            end
          end
          exp_mem[ADDR_C / 4 + r * (exp_w - 2) + c] = acc;
        end
      end
      // The program compares in index order and stops at the first mismatch,
      // so the number of comparisons it must perform is predictable.
      exp_first_mismatch = -1;
      for (idx = 0; idx < exp_n; idx = idx + 1) begin
        if ((exp_first_mismatch < 0)
            && (in_mem[ADDR_GOLDEN / 4 + idx] !== exp_mem[ADDR_C / 4 + idx])) begin
          exp_first_mismatch = idx;
        end
      end
      exp_cmp_count = (exp_first_mismatch < 0) ? exp_n : (exp_first_mismatch + 1);
      exp_status    = (exp_first_mismatch < 0) ? 32'h0000_0001 : 32'h0000_0000;
      exp_mem[2]    = exp_status;
      exp_led       = exp_status;
    end
  endtask

  // Expected C of one output element, by index
  function [31:0] exp_c(input integer idx);
    begin
      exp_c = exp_mem[ADDR_C / 4 + idx];
    end
  endfunction

endmodule
