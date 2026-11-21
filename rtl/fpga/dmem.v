// ---------------------------------------------------------------------------
// Module   : dmem (FPGA variant)
// Function : 4 KiB data RAM (1024 x 32 bit) inferred as single-port block
//            RAM with byte enables. Write and registered read both happen on
//            the falling edge of i_clk (read-first: same-address read during
//            write returns old data), so the single-cycle CPU gets load data
//            before the next rising edge. Same module name and ports as
//            rtl/dmem.v; used only in the synthesis file list.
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
  output reg  [31:0] o_rdata
);

  // OPEN-001: Verilog-2005 byte-write template replaces logic [3:0][7:0]
  (* ram_style = "block" *) reg [31:0] mem [0:1023];

  // Optional image load to initialize the block RAM
  initial begin
    if (INIT_FILE != "") begin
      $readmemh(INIT_FILE, mem);
    end
  end

  // Single port on the falling edge: read-first, byte-lane write
  always @(negedge i_clk) begin
    o_rdata <= mem[i_addr];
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

endmodule
