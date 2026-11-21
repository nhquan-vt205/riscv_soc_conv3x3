// ---------------------------------------------------------------------------
// Module   : dmem (simulation variant)
// Function : 4 KiB data RAM (1024 x 32 bit). Combinational read, byte-enable
//            write on the rising edge, not cleared by reset. Array name mem
//            is probed by the testbench (dut.u_dmem.mem).
//            FPGA variant with the same module name and ports:
//            rtl/fpga/dmem.v (the file list selects exactly one).
// Spec     : doc/spec/architecture/dmem_spec.md
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module dmem #(
  parameter INIT_FILE = ""
) (
  input  wire        i_clk,
  input  wire [9:0]  i_addr,
  input  wire [31:0] i_wdata,
  input  wire [3:0]  i_be,
  input  wire        i_we,
  output wire [31:0] o_rdata
);

  reg [31:0] mem [0:1023];  // data storage, 4 byte lanes per word

  // Optional image load; empty INIT_FILE = no load
  initial begin
    if (INIT_FILE != "") begin
      $readmemh(INIT_FILE, mem);
    end
  end

  // Byte-lane write at the rising edge
  always @(posedge i_clk) begin
    if (i_we) begin
      if (i_be[0]) begin
        mem[i_addr][7:0] <= i_wdata[7:0];
      end
      if (i_be[1]) begin
        mem[i_addr][15:8] <= i_wdata[15:8];
      end
      if (i_be[2]) begin
        mem[i_addr][23:16] <= i_wdata[23:16];
      end
      if (i_be[3]) begin
        mem[i_addr][31:24] <= i_wdata[31:24];
      end
    end
  end

  // Combinational read: a load right after a store sees the new value
  assign o_rdata = mem[i_addr];

endmodule
