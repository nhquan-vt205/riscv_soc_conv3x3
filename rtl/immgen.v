// ---------------------------------------------------------------------------
// Module   : immgen
// Function : Immediate generator, decoded on the full 7-bit opcode; any other
//            opcode (including opcode[1:0] != 2'b11) gives 0.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module immgen (
  input  wire [31:0] i_inst,
  output reg  [31:0] o_imm
);

  wire [6:0] opcode;

  assign opcode = i_inst[6:0];

  always @(*) begin
    o_imm = 32'h0000_0000;
    case (opcode)
      7'b001_0011, 7'b000_0011, 7'b110_0111: begin  // I: OP-IMM, LOAD, JALR
        o_imm = {{21{i_inst[31]}}, i_inst[30:20]};
      end
      7'b010_0011: begin                            // S: STORE
        o_imm = {{20{i_inst[31]}}, i_inst[31:25], i_inst[11:7]};
      end
      7'b110_0011: begin                            // B: BRANCH
        o_imm = {{20{i_inst[31]}}, i_inst[7], i_inst[30:25], i_inst[11:8], 1'b0};
      end
      7'b110_1111: begin                            // J: JAL
        o_imm = {{12{i_inst[31]}}, i_inst[19:12], i_inst[20], i_inst[30:21], 1'b0};
      end
      7'b011_0111, 7'b001_0111: begin               // U: LUI, AUIPC
        o_imm = {i_inst[31:12], 12'h000};
      end
      default: begin
        o_imm = 32'h0000_0000;
      end
    endcase
  end

endmodule
