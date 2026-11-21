// ---------------------------------------------------------------------------
// Module   : tb_conv_mmio_drv
// Role     : Driver of every conv_mmio input except clock/reset (only
//            driver of we, re, off, wdata). One MMIO access occupies one
//            clock cycle: inputs are applied at posedge + #1 and the access
//            takes effect at the next rising edge. Idle = no access with
//            off = CONV_STATUS, so the checker watches STATUS in every idle
//            cycle.
// Ports    : clk; drives we, re, off, wdata.
// Callers  : tb_conv_mmio sequence tasks (idle, write, read, wait_cycles).
// Logs     : [WAIT] n cycles (accesses are logged by u_chk at completion).
// ---------------------------------------------------------------------------
module tb_conv_mmio_drv (
  input  wire        clk,
  input  wire [31:0] clk_cnt,
  output reg         we,
  output reg         re,
  output reg  [5:0]  off,
  output reg  [31:0] wdata
);

  localparam OFF_STATUS = 6'd1;

  initial begin
    we    = 1'b0;
    re    = 1'b0;
    off   = OFF_STATUS;
    wdata = 32'h0000_0000;
  end

  task idle;
    begin
      we    = 1'b0;
      re    = 1'b0;
      off   = OFF_STATUS;
      wdata = 32'h0000_0000;
    end
  endtask

  task write(input [5:0] w_off, input [31:0] w_data);
    begin
      @(posedge clk);
      #1;
      we    = 1'b1;
      re    = 1'b0;
      off   = w_off;
      wdata = w_data;
    end
  endtask

  task read(input [5:0] r_off);
    begin
      @(posedge clk);
      #1;
      we    = 1'b0;
      re    = 1'b1;
      off   = r_off;
      wdata = 32'h0000_0000;
    end
  endtask

  task wait_cycles(input integer n);
    integer         i;
    integer         c0;
    reg [8*320-1:0] text;
    begin
      @(posedge clk);
      #1;
      idle;
      c0 = clk_cnt;
      $sformat(text, "%0d cycles, no access, off = CONV_STATUS (clk=%0d..%0d)", n, c0, c0 + n - 1);
      tb_conv_mmio.u_log.info($time, "WAIT", text);
      for (i = 1; i < n; i = i + 1) begin
        @(posedge clk);
        #1;
      end
    end
  endtask

endmodule
