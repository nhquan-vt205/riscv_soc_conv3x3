// ---------------------------------------------------------------------------
// Module   : controlunit
// Function : Combinational decoder. Classes use opcode[6:2]; o_insn_vld = 1 only
//            for the 37 supported RV32I encodings (opcode[1:0] = 2'b11 and a
//            legal funct3/funct7). Side effects (rd write, memory write, PC
//            jump, alu_op) are gated by o_insn_vld.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module controlunit (
  input  wire [31:0] i_instr,
  input  wire        i_br_less,
  input  wire        i_br_equal,
  output wire        o_insn_vld,
  output wire        o_rd_wren,
  output wire        o_br_un,
  output wire        o_mem_wren,
  output wire        o_pc_sel,
  output wire        o_opa_sel,
  output wire        o_opb_sel,
  output wire [1:0]  o_wb_sel,
  output wire [3:0]  o_alu_op
);

  // opcode[6:2] class codes
  localparam OPC_LOAD   = 5'b0_0000;
  localparam OPC_OP_IMM = 5'b0_0100;
  localparam OPC_AUIPC  = 5'b0_0101;
  localparam OPC_STORE  = 5'b0_1000;
  localparam OPC_OP     = 5'b0_1100;
  localparam OPC_LUI    = 5'b0_1101;
  localparam OPC_BRANCH = 5'b1_1000;
  localparam OPC_JALR   = 5'b1_1001;
  localparam OPC_JAL    = 5'b1_1011;

  wire [4:0] opc;
  wire [2:0] funct3;
  wire [6:0] funct7;
  wire       word32;      // opcode[1:0] = 2'b11

  // Instruction classes (opcode[6:2] only)
  wire       cls_r;
  wire       cls_i;
  wire       cls_l;
  wire       cls_s;
  wire       cls_b;
  wire       cls_jal;
  wire       cls_jalr;
  wire       cls_lui;
  wire       cls_auipc;

  // Branch kinds
  wire       beq;
  wire       bne;
  wire       blt;
  wire       bge;
  wire       bltu;
  wire       bgeu;

  // Encoding legality per class
  wire       f7_zero;
  wire       f7_alt;
  wire       vld_b;
  wire       vld_l;
  wire       vld_s;
  wire       vld_i;
  wire       vld_r;
  wire       vld;
  wire       pc_sel_raw;
  wire [3:0] alu_op_raw;

  assign opc    = i_instr[6:2];
  assign funct3 = i_instr[14:12];
  assign funct7 = i_instr[31:25];
  assign word32 = (i_instr[1:0] == 2'b11);

  assign cls_r     = (opc == OPC_OP);
  assign cls_i     = (opc == OPC_OP_IMM);
  assign cls_l     = (opc == OPC_LOAD);
  assign cls_s     = (opc == OPC_STORE);
  assign cls_b     = (opc == OPC_BRANCH);
  assign cls_jal   = (opc == OPC_JAL);
  assign cls_jalr  = (opc == OPC_JALR);
  assign cls_lui   = (opc == OPC_LUI);
  assign cls_auipc = (opc == OPC_AUIPC);

  assign beq  = cls_b & (funct3 == 3'b000);
  assign bne  = cls_b & (funct3 == 3'b001);
  assign blt  = cls_b & (funct3 == 3'b100);
  assign bge  = cls_b & (funct3 == 3'b101);
  assign bltu = cls_b & (funct3 == 3'b110);
  assign bgeu = cls_b & (funct3 == 3'b111);

  // Legal funct3/funct7 combinations (standard RV32I encodings)
  assign f7_zero = (funct7 == 7'b000_0000);
  assign f7_alt  = (funct7 == 7'b010_0000);
  assign vld_b   = (funct3 != 3'b010) & (funct3 != 3'b011);
  assign vld_l   = (funct3 == 3'b000) | (funct3 == 3'b001) | (funct3 == 3'b010)
                 | (funct3 == 3'b100) | (funct3 == 3'b101);
  assign vld_s   = (funct3 == 3'b000) | (funct3 == 3'b001) | (funct3 == 3'b010);
  assign vld_i   = ((funct3 != 3'b001) & (funct3 != 3'b101))
                 | ((funct3 == 3'b001) & f7_zero)
                 | ((funct3 == 3'b101) & (f7_zero | f7_alt));
  assign vld_r   = f7_zero | (f7_alt & ((funct3 == 3'b000) | (funct3 == 3'b101)));

  assign vld = word32 & ( cls_lui | cls_auipc | cls_jal
                        | (cls_jalr & (funct3 == 3'b000))
                        | (cls_b & vld_b)
                        | (cls_l & vld_l)
                        | (cls_s & vld_s)
                        | (cls_i & vld_i)
                        | (cls_r & vld_r));

  // Ungated control equations
  assign pc_sel_raw = cls_jal | cls_jalr
                    | (beq & i_br_equal)
                    | (bne & ~i_br_equal)
                    | ((blt | bltu) & i_br_less)
                    | ((bge | bgeu) & ~i_br_less);

  assign alu_op_raw[3]   = (funct7[5] & (cls_r | (cls_i & (funct3 == 3'b101)))) | cls_lui;
  assign alu_op_raw[2:0] = (funct3 & {3{cls_r | cls_i}}) | {3{cls_lui}};

  // Outputs
  assign o_insn_vld  = vld;
  assign o_opa_sel   = cls_b | cls_jal | cls_auipc;
  assign o_opb_sel   = ~cls_r;
  assign o_wb_sel[1] = cls_l;
  assign o_wb_sel[0] = cls_r | cls_i | cls_lui | cls_auipc;
  assign o_br_un     = ~(bltu | bgeu);
  assign o_rd_wren   = vld & ~cls_s & ~cls_b;
  assign o_mem_wren  = vld & cls_s;
  assign o_pc_sel    = vld & pc_sel_raw;
  assign o_alu_op    = alu_op_raw & {4{vld}};

endmodule
