// ---------------------------------------------------------------------------
// Module   : tb_conv_mmio_model
// Role     : Golden reference model of conv_mmio, written from
//            doc/spec/riscv_soc_conv3x3_design_spec.md (register map section 11.1,
//            operations and timing section 10):
//              - o_hit = (off <= 9); unmapped offsets read 0
//              - CONV_CTRL reads 0; STATUS = {DONE, BUSY}
//              - START accepted when BUSY = 0; BUSY for 28*N + 1 cycles
//                after the START cycle (N = (W-2)*(H-2) when 3 <= W,H <= 16,
//                else N = 0), then DONE = 1 until the next accepted START
//              - IMG_DATA / KER_DATA writes ignored while BUSY or with the
//                pointer out of range (256 / 9), else stored + pointer + 1
//              - OUT_DATA read returns 0 while BUSY or out of range (196),
//                else the output value; pointer + 1 on an effective read
//              - IMG_DATA read zero-extended, KER_DATA read sign-extended
//              - C[r][c] = sum K[i][j] * IMG[(r+i)*W + c+j] (valid, stride 1)
//            State follows clk / rst_n and the monitor input samples; the
//            memories keep their content through reset (no reset in spec).
//            Never reads a DUT output or DUT internal state.
// Ports    : clk, rst_n, monitor input samples.
// Callers  : u_chk (exp_read, exp_hit).
// ---------------------------------------------------------------------------
module tb_conv_mmio_model (
  input wire        clk,
  input wire        rst_n,
  input wire        s_we,
  input wire        s_re,
  input wire [5:0]  s_off,
  input wire [31:0] s_wdata
);

  localparam OFF_CTRL     = 6'd0;
  localparam OFF_STATUS   = 6'd1;
  localparam OFF_WIDTH    = 6'd2;
  localparam OFF_HEIGHT   = 6'd3;
  localparam OFF_IMG_ADDR = 6'd4;
  localparam OFF_IMG_DATA = 6'd5;
  localparam OFF_KER_ADDR = 6'd6;
  localparam OFF_KER_DATA = 6'd7;
  localparam OFF_OUT_ADDR = 6'd8;
  localparam OFF_OUT_DATA = 6'd9;

  reg [31:0] width;
  reg [31:0] height;
  reg [31:0] img_addr;
  reg [31:0] ker_addr;
  reg [31:0] out_addr;
  reg        busy;
  reg        done;
  integer    busy_rem;
  reg [7:0]  img [0:255];
  reg [7:0]  ker [0:8];
  reg [31:0] out [0:195];

  initial begin
    width    = 32'h0000_0000;
    height   = 32'h0000_0000;
    img_addr = 32'h0000_0000;
    ker_addr = 32'h0000_0000;
    out_addr = 32'h0000_0000;
    busy     = 1'b0;
    done     = 1'b0;
    busy_rem = 0;
  end

  function exp_hit(input [5:0] off);
    begin
      exp_hit = (off <= OFF_OUT_DATA);
    end
  endfunction

  function [31:0] exp_read(input [5:0] off);
    begin
      case (off)
        OFF_STATUS   : exp_read = {30'h0, done, busy};
        OFF_WIDTH    : exp_read = width;
        OFF_HEIGHT   : exp_read = height;
        OFF_IMG_ADDR : exp_read = img_addr;
        OFF_IMG_DATA : exp_read = (img_addr < 256) ? {24'h0, img[img_addr]} : 32'h0;
        OFF_KER_ADDR : exp_read = ker_addr;
        OFF_KER_DATA : exp_read = (ker_addr < 9) ? {{24{ker[ker_addr][7]}}, ker[ker_addr]} : 32'h0;
        OFF_OUT_ADDR : exp_read = out_addr;
        OFF_OUT_DATA : exp_read = (!busy && (out_addr < 196)) ? out[out_addr] : 32'h0;
        default      : exp_read = 32'h0000_0000;
      endcase
    end
  endfunction

  // Valid convolution of the stored image / kernel; returns N
  task compute(output integer n);
    integer r;
    integer c;
    integer i;
    integer j;
    integer acc;
    integer w;
    integer h;
    begin
      if ((width >= 3) && (width <= 16) && (height >= 3) && (height <= 16)) begin
        w = width;
        h = height;
        n = (w - 2) * (h - 2);
        for (r = 0; r < h - 2; r = r + 1) begin
          for (c = 0; c < w - 2; c = c + 1) begin
            acc = 0;
            for (i = 0; i < 3; i = i + 1) begin
              for (j = 0; j < 3; j = j + 1) begin
                acc = acc + $signed(ker[3 * i + j]) * $signed({1'b0, img[(r + i) * w + c + j]});
              end
            end
            out[r * (w - 2) + c] = acc;
          end
        end
      end else begin
        n = 0;
      end
    end
  endtask

  // Register update at every rising edge from the sample of that cycle
  always @(posedge clk) begin : update
    integer n;
    if (rst_n !== 1'b1) begin
      width    = 32'h0000_0000;
      height   = 32'h0000_0000;
      img_addr = 32'h0000_0000;
      ker_addr = 32'h0000_0000;
      out_addr = 32'h0000_0000;
      busy     = 1'b0;
      done     = 1'b0;
      busy_rem = 0;
    end else begin
      // Effective accesses use BUSY of the cycle before the edge
      if (s_we === 1'b1) begin
        case (s_off)
          OFF_WIDTH    : width    = s_wdata;
          OFF_HEIGHT   : height   = s_wdata;
          OFF_IMG_ADDR : img_addr = s_wdata;
          OFF_KER_ADDR : ker_addr = s_wdata;
          OFF_OUT_ADDR : out_addr = s_wdata;
          OFF_IMG_DATA : begin
            if (!busy && (img_addr < 256)) begin
              img[img_addr] = s_wdata[7:0];
              img_addr      = img_addr + 1;
            end
          end
          OFF_KER_DATA : begin
            if (!busy && (ker_addr < 9)) begin
              ker[ker_addr] = s_wdata[7:0];
              ker_addr      = ker_addr + 1;
            end
          end
          default      : begin
          end
        endcase
      end
      if ((s_re === 1'b1) && (s_off == OFF_OUT_DATA) && !busy && (out_addr < 196)) begin
        out_addr = out_addr + 1;
      end
      // BUSY / DONE
      if ((s_we === 1'b1) && (s_off == OFF_CTRL) && s_wdata[0] && !busy) begin
        compute(n);
        busy     = 1'b1;
        done     = 1'b0;
        busy_rem = 28 * n + 1;
      end else if (busy) begin
        busy_rem = busy_rem - 1;
        if (busy_rem == 0) begin
          busy = 1'b0;
          done = 1'b1;
        end
      end
    end
  end

endmodule
