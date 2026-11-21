// ---------------------------------------------------------------------------
// Module   : imem
// Function : 2 KiB instruction ROM (512 x 32 bit), combinational read from
//            the PC (word index i_addr[10:2]; i_addr[31:11] and i_addr[1:0]
//            ignored, so the PC aliases every 2 KiB). Logic ROM, no write
//            port, no clock, no reset. Array name mem is probed by the
//            testbench (dut.u_imem.mem).
// Spec     : doc/spec/architecture/imem_spec.md
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module imem #(
  parameter INIT_FILE = "imem.hex"
) (
  input  wire [31:0] i_addr,
  output wire [31:0] o_rdata
);

  reg [31:0] mem [0:511];   // ROM contents

  integer init_idx;

  // Cleared to 0, then the program image; words missing from the file stay 0
  initial begin
    for (init_idx = 0; init_idx < 512; init_idx = init_idx + 1) begin
      mem[init_idx] = 32'h0000_0000;
    end
    if (INIT_FILE != "") begin
      $readmemh(INIT_FILE, mem);
    end
  end

  assign o_rdata = mem[i_addr[10:2]];

endmodule
