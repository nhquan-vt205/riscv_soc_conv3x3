// ---------------------------------------------------------------------------
// Module   : single_cycle
// Function : RV32I single-cycle CPU, 37 instructions (no FENCE, ECALL,
//            EBREAK). Every instruction completes in one cycle. IMEM and the
//            data bus are external (Harvard). Invalid words (o_insn_vld = 0)
//            write no register, access no memory and go to PC + 4.
//            i_reset is active-low; internally inverted to active-high.
//            Names register_file, reg_array, rd_wren, instr, wb_data are
//            probed by the testbench and must be kept.
// Spec     : doc/spec/architecture/single_cycle_spec.md
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module single_cycle (
  input  wire        i_clk,
  input  wire        i_reset,
  output wire [31:0] o_imem_addr,
  input  wire [31:0] i_imem_rdata,
  output wire [31:0] o_bus_addr,
  output wire [31:0] o_bus_wdata,
  output wire [3:0]  o_bus_be,
  output wire        o_bus_we,
  output wire        o_bus_re,
  input  wire [31:0] i_bus_rdata,
  output wire [31:0] o_pc_debug,
  output wire        o_insn_vld
);

  wire        rst;         // active-high reset for PC and register file
  wire [31:0] pc;
  wire [31:0] pc_four;
  wire [31:0] pc_next;
  wire [31:0] instr;
  wire [31:0] rs1_data;
  wire [31:0] rs2_data;
  wire [31:0] imm;
  wire [31:0] operand_a;
  wire [31:0] operand_b;
  wire [31:0] alu_data;
  wire [31:0] ld_data;
  wire [31:0] wb_data;
  wire        br_less;
  wire        br_equal;
  wire        br_un;
  wire        insn_vld;
  wire        rd_wren;
  wire        mem_wren;
  wire        pc_sel;
  wire        opa_sel;
  wire        opb_sel;
  wire [1:0]  wb_sel;
  wire [3:0]  alu_op;
  wire        ld_en;       // valid load: drives o_bus_re

  assign rst   = ~i_reset;
  assign instr = i_imem_rdata;

  // PC + 4
  fa_32 pc_4 (
    .a    (pc),
    .b    (32'h0000_0004),
    .cin  (1'b0),
    .s    (pc_four),
    .cout ()
  );

  pc_reg u_pc (
    .i_clk      (i_clk),
    .i_reset    (rst),
    .pc_sel     (pc_sel),
    .i_alu_data (alu_data),
    .pc_four    (pc_four),
    .o_pc       (pc),
    .pc_next    (pc_next)
  );

  regfile register_file (
    .i_clk      (i_clk),
    .i_reset    (rst),
    .i_rs1_addr (instr[19:15]),
    .i_rs2_addr (instr[24:20]),
    .i_rd_addr  (instr[11:7]),
    .i_rd_data  (wb_data),
    .i_rd_wren  (rd_wren),
    .o_rs1_data (rs1_data),
    .o_rs2_data (rs2_data)
  );

  immgen morongbit (
    .i_inst (instr),
    .o_imm  (imm)
  );

  controlunit control (
    .i_instr    (instr),
    .i_br_less  (br_less),
    .i_br_equal (br_equal),
    .o_insn_vld (insn_vld),
    .o_rd_wren  (rd_wren),
    .o_br_un    (br_un),
    .o_mem_wren (mem_wren),
    .o_pc_sel   (pc_sel),
    .o_opa_sel  (opa_sel),
    .o_opb_sel  (opb_sel),
    .o_wb_sel   (wb_sel),
    .o_alu_op   (alu_op)
  );

  BRC branch_compare (
    .i_rs1_data (rs1_data),
    .i_rs2_data (rs2_data),
    .i_br_un    (br_un),
    .o_br_less  (br_less),
    .o_br_equal (br_equal)
  );

  // Operand select
  assign operand_a = opa_sel ? pc  : rs1_data;
  assign operand_b = opb_sel ? imm : rs2_data;

  alu alu_unit (
    .i_op_a     (operand_a),
    .i_op_b     (operand_b),
    .i_alu_op   (alu_op),
    .o_alu_data (alu_data)
  );

  assign ld_en = insn_vld & wb_sel[1];

  lsu LSU (
    .i_lsu_addr  (alu_data),
    .i_st_data   (rs2_data),
    .i_lsu_wren  (mem_wren),
    .i_lsu_rden  (ld_en),
    .i_funct3    (instr[14:12]),
    .o_ld_data   (ld_data),
    .o_bus_addr  (o_bus_addr),
    .o_bus_wdata (o_bus_wdata),
    .o_bus_be    (o_bus_be),
    .o_bus_we    (o_bus_we),
    .o_bus_re    (o_bus_re),
    .i_bus_rdata (i_bus_rdata)
  );

  // Write-back select: 00 pc_four, 01 alu_data, 10 ld_data, 11 unused
  mux4to1 mux4 (
    .a   (pc_four),
    .b   (alu_data),
    .c   (ld_data),
    .d   (32'h0000_0000),
    .sel (wb_sel),
    .y   (wb_data)
  );

  assign o_imem_addr = pc;
  assign o_pc_debug  = pc;
  assign o_insn_vld  = insn_vld;

endmodule
