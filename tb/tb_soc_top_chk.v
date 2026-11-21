// ---------------------------------------------------------------------------
// Module   : tb_soc_top_chk
// Role     : Checker. Two jobs:
//            1. Every pixel sample of the monitor (one comparison of the CPU)
//               is compared against u_model and logged with both values:
//               C computed by the CPU and GOLDEN it read. A matching element
//               ends in OK, a wrong one in FAIL.
//            2. At program end (final_check): the number of comparisons the
//               CPU performed, every C element of the DMEM dump, and o_led
//               (the LED_OUT register the CPU wrote), all against u_model.
//            Per sample it also checks o_insn_vld and the decoder flags:
//            o_unmapped -> WARNING, o_mmio_subword -> ERROR (IF-006).
// Ports    : clk, rst_n, monitor samples.
// Callers  : tb_soc_top.run_to_halt (final_check).
// ---------------------------------------------------------------------------
module tb_soc_top_chk #(
  parameter CHK_DLY = 1
) (
  input wire        clk,
  input wire        rst_n,
  input wire [31:0] s_led,
  input wire        s_insn_vld,
  input wire        s_unmapped,
  input wire        s_mmio_subword,
  input wire [63:0] s_time,
  input wire        s_pix_vld,
  input wire [31:0] s_pix_idx,
  input wire [31:0] s_pix_c,
  input wire [31:0] s_pix_golden
);

  localparam ADDR_C     = 'h120;
  localparam MAX_DETAIL = 8;   // individual C FAIL lines printed by final_check

  reg [31:0] act_mem [0:1023]; // DMEM dump after the program
  reg        vld_err;          // o_insn_vld = 0 episode open
  integer    cmp_count;        // comparisons observed

  initial begin
    vld_err   = 1'b0;
    cmp_count = 0;
  end

  // Per-sample checks
  always @(negedge clk) begin
    #CHK_DLY;
    if (($time > CHK_DLY) && (rst_n === 1'b1)) begin
      if ((s_insn_vld !== 1'b1) && !vld_err) begin
        vld_err = 1'b1;
        tb_soc_top.u_log.error_msg(s_time, "PROTOCOL ERROR", "o_insn_vld = 0: unsupported word fetched");
      end else if (s_insn_vld === 1'b1) begin
        vld_err = 1'b0;
      end
      if (s_unmapped === 1'b1) begin
        tb_soc_top.u_log.info(s_time, "WARNING", "u_dec.o_unmapped = 1 (unmapped data access)");
      end
      if (s_mmio_subword === 1'b1) begin
        tb_soc_top.u_log.error_msg(s_time, "PROTOCOL ERROR", "u_dec.o_mmio_subword = 1 (sub-word MMIO access)");
      end
      // One comparison of the CPU: log both values, verdict from the model
      if (s_pix_vld === 1'b1) begin
        cmp_count = cmp_count + 1;
        tb_soc_top.u_log.pixel(s_time, s_pix_idx,
                               s_pix_idx / (tb_soc_top.u_model.exp_w - 2),
                               s_pix_idx % (tb_soc_top.u_model.exp_w - 2),
                               s_pix_c, s_pix_golden,
                               tb_soc_top.u_model.exp_c(s_pix_idx),
                               (s_pix_c === tb_soc_top.u_model.exp_c(s_pix_idx)));
      end
    end
  end

  task final_check(input [8*256-1:0] dump_file);
    integer        idx;
    integer        n_match;
    integer        n_fail;
    reg [8*64-1:0] text;
    begin
      $readmemh(dump_file, act_mem);
      // Every comparison the program must perform was observed
      $sformat(text, "comparisons performed by the CPU");
      tb_soc_top.u_log.check(s_time, "CHECK", text, tb_soc_top.u_model.exp_cmp_count, cmp_count);
      // Every C element of the dump, including the ones the CPU did not compare
      n_match = 0;
      n_fail  = 0;
      for (idx = 0; idx < tb_soc_top.u_model.exp_n; idx = idx + 1) begin
        if (act_mem[ADDR_C / 4 + idx] === tb_soc_top.u_model.exp_c(idx)) begin
          n_match = n_match + 1;
        end else begin
          n_fail = n_fail + 1;
          if (n_fail <= MAX_DETAIL) begin
            $sformat(text, "C[%0d][%0d] in DMEM @0x%h", idx / (tb_soc_top.u_model.exp_w - 2),
                     idx % (tb_soc_top.u_model.exp_w - 2), ADDR_C + 4 * idx);
            tb_soc_top.u_log.check(s_time, "CHECK", text, tb_soc_top.u_model.exp_c(idx),
                                   act_mem[ADDR_C / 4 + idx]);
          end
        end
      end
      $sformat(text, "C elements matching the model (of %0d)", tb_soc_top.u_model.exp_n);
      tb_soc_top.u_log.check(s_time, "CHECK", text, tb_soc_top.u_model.exp_n, n_match);
      // LED_OUT register written by the CPU: PASS = 1, FAIL = 0
      tb_soc_top.u_log.check(s_time, "CHECK", "LED_OUT register (o_led)", tb_soc_top.u_model.exp_led, s_led);
    end
  endtask

endmodule
