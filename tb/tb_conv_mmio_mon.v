// ---------------------------------------------------------------------------
// Module   : tb_conv_mmio_mon
// Role     : Monitor. Samples every conv_mmio pin at each falling edge:
//            inputs as really applied (s_we, s_re, s_off, s_wdata) and
//            outputs (s_rdata, s_hit), plus the sample time s_time (only
//            driver of all s_*).
// Ports    : clk, rst_n, DUT pins.
// Logs     : [OBSERVE] CONV_STATUS: old -> new while STATUS is addressed
//            without an access (BUSY / DONE edges).
// ---------------------------------------------------------------------------
module tb_conv_mmio_mon (
  input  wire        clk,
  input  wire        rst_n,
  input  wire        we,
  input  wire        re,
  input  wire [5:0]  off,
  input  wire [31:0] wdata,
  input  wire [31:0] rdata,
  input  wire        hit,
  output reg         s_we,
  output reg         s_re,
  output reg  [5:0]  s_off,
  output reg  [31:0] s_wdata,
  output reg  [31:0] s_rdata,
  output reg         s_hit,
  output reg  [63:0] s_time
);

  localparam OFF_STATUS = 6'd1;

  reg [31:0]      last_status;
  reg [8*320-1:0] text;

  initial begin
    s_we        = 1'b0;
    s_re        = 1'b0;
    s_off       = 6'd0;
    s_wdata     = 32'h0000_0000;
    s_rdata     = 32'h0000_0000;
    s_hit       = 1'b0;
    s_time      = 64'd0;
    last_status = 32'h0000_0000;
  end

  always @(negedge clk) begin
    if ($time > 0) begin
      s_we    = we;
      s_re    = re;
      s_off   = off;
      s_wdata = wdata;
      s_rdata = rdata;
      s_hit   = hit;
      s_time  = $time;
      if ((rst_n === 1'b1) && (off === OFF_STATUS) && (we !== 1'b1)) begin
        if (rdata !== last_status) begin
          $sformat(text, "CONV_STATUS: 0x%h -> 0x%h", last_status, rdata);
          tb_conv_mmio.u_log.info($time, "OBSERVE", text);
        end
        last_status = rdata;
      end
      if (rst_n !== 1'b1) begin
        last_status = 32'h0000_0000;
      end
    end
  end

endmodule
