// ---------------------------------------------------------------------------
// Module   : conv_core
// Function : Loop-controlled 3x3 valid convolution engine (FSMD).
//            The controller maps the software loop nest of Implementation A
//            to hardware:  for row / for col / for tap(kr, kc)
//              acc += img[(row+kr)*W + col+kc] * ker[kr*3+kc]
//            using ONE mul_core (u_mul) that computes exactly one product per
//            kernel tap. Per tap: S_MUL (issue product) -> S_WAIT (2 cycles,
//            accumulate on o_done). After tap 8: S_WRITE stores acc into the
//            output memory and advances col/row. Address generation is
//            incremental (no multiplier): the image index steps +1 inside a
//            kernel row, +(W-2) to the next kernel row, and the window base
//            steps +1 per column and +3 per row wrap.
//            Timing: 3 cycles per tap, 28 cycles per output pixel; for N
//            output pixels BUSY lasts 28*N + 1 cycles.
//            A START with W or H outside 3..16 performs no computation and
//            finishes at once (S_IDLE -> S_FINISH -> S_IDLE).
//            Signed meaning is carried by explicit sign extension; the
//            design uses no signed declarations and no '*' operator.
// Spec     : doc/spec/riscv_soc_conv3x3_design_spec.md (9, 10.1, 10.2, 10.3, REQ-FUNC-001..006, REQ-PERF-001)
// ---------------------------------------------------------------------------
module conv_core (
  input  wire        i_clk,
  input  wire        i_reset,     // active-high, asynchronous
  input  wire        i_start,     // one-cycle START pulse from ctrl_status
  input  wire [31:0] i_width,     // IMG_WIDTH register (sampled at START)
  input  wire [31:0] i_height,    // IMG_HEIGHT register (sampled at START)
  output wire [7:0]  o_img_idx,   // image memory read index
  input  wire [7:0]  i_img_pix,   // unsigned 8-bit pixel at o_img_idx
  output wire [3:0]  o_ker_idx,   // kernel memory read index (tap 0..8)
  input  wire [7:0]  i_ker_coef,  // two's-complement 8-bit coefficient
  output wire        o_out_we,    // output memory write strobe
  output wire [7:0]  o_out_idx,   // output memory write index
  output wire [31:0] o_out_data,  // two's-complement 32-bit output pixel
  output wire        o_finish     // one-cycle finish pulse to ctrl_status
);

  // FSM state encoding
  localparam [2:0] S_IDLE   = 3'd0;
  localparam [2:0] S_MUL    = 3'd1;
  localparam [2:0] S_WAIT   = 3'd2;
  localparam [2:0] S_WRITE  = 3'd3;
  localparam [2:0] S_FINISH = 3'd4;

  reg  [2:0]  state_q;
  reg  [4:0]  w_q;        // latched width  (3..16)
  reg  [4:0]  h_q;        // latched height (3..16)
  reg  [3:0]  row_q;      // output row    0..H-3
  reg  [3:0]  col_q;      // output column 0..W-3
  reg  [1:0]  kr_q;       // kernel row    0..2
  reg  [1:0]  kc_q;       // kernel column 0..2
  reg  [3:0]  tap_q;      // kernel tap    0..8 (= kr*3 + kc)
  reg  [7:0]  base_q;     // image index of window top-left = row*W + col
  reg  [7:0]  pix_idx_q;  // image index of current tap = base + kr*W + kc
  reg  [7:0]  out_idx_q;  // output index = row*(W-2) + col
  reg  [31:0] acc_q;      // signed accumulator

  wire        dims_ok;
  wire        last_tap;
  wire        last_col;
  wire        last_row;
  wire [7:0]  w_ext;
  wire        mul_start;
  wire        mul_done;
  wire [31:0] mul_result;
  wire [15:0] mul_a;
  wire [15:0] mul_b;

  // Dimension check over the full 32-bit register values
  assign dims_ok = (i_width  >= 32'd3) && (i_width  <= 32'd16) &&
                   (i_height >= 32'd3) && (i_height <= 32'd16);

  assign w_ext    = {3'b000, w_q};
  assign last_tap = (tap_q == 4'd8);
  assign last_col = ({1'b0, col_q} == (w_q - 5'd3));
  assign last_row = ({1'b0, row_q} == (h_q - 5'd3));

  // Operands of the single multiplier: zero-extended pixel, sign-extended coefficient
  assign mul_start = (state_q == S_MUL);
  assign mul_a     = {8'h00, i_img_pix};
  assign mul_b     = {{8{i_ker_coef[7]}}, i_ker_coef};

  mul_core u_mul (
    .i_clk    (i_clk),
    .i_reset  (i_reset),
    .i_start  (mul_start),
    .i_a      (mul_a),
    .i_b      (mul_b),
    .o_done   (mul_done),
    .o_result (mul_result)
  );

  // FSMD: controller and datapath registers
  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      state_q   <= S_IDLE;
      w_q       <= 5'd0;
      h_q       <= 5'd0;
      row_q     <= 4'd0;
      col_q     <= 4'd0;
      kr_q      <= 2'd0;
      kc_q      <= 2'd0;
      tap_q     <= 4'd0;
      base_q    <= 8'd0;
      pix_idx_q <= 8'd0;
      out_idx_q <= 8'd0;
      acc_q     <= 32'h0000_0000;
    end else begin
      case (state_q)
        S_IDLE: begin
          if (i_start) begin
            if (dims_ok) begin
              state_q   <= S_MUL;
              w_q       <= i_width[4:0];
              h_q       <= i_height[4:0];
              row_q     <= 4'd0;
              col_q     <= 4'd0;
              kr_q      <= 2'd0;
              kc_q      <= 2'd0;
              tap_q     <= 4'd0;
              base_q    <= 8'd0;
              pix_idx_q <= 8'd0;
              out_idx_q <= 8'd0;
              acc_q     <= 32'h0000_0000;
            end else begin
              state_q   <= S_FINISH;
            end
          end
        end

        // One product request per tap
        S_MUL: begin
          state_q <= S_WAIT;
        end

        // Wait for the product, accumulate, step the kernel tap
        S_WAIT: begin
          if (mul_done) begin
            acc_q <= acc_q + mul_result;
            if (last_tap) begin
              state_q <= S_WRITE;
            end else begin
              state_q <= S_MUL;
              tap_q   <= tap_q + 4'd1;
              if (kc_q == 2'd2) begin
                kc_q      <= 2'd0;
                kr_q      <= kr_q + 2'd1;
                pix_idx_q <= pix_idx_q + w_ext - 8'd2;
              end else begin
                kc_q      <= kc_q + 2'd1;
                pix_idx_q <= pix_idx_q + 8'd1;
              end
            end
          end
        end

        // Store the output pixel, step the window
        S_WRITE: begin
          out_idx_q <= out_idx_q + 8'd1;
          acc_q     <= 32'h0000_0000;
          tap_q     <= 4'd0;
          kr_q      <= 2'd0;
          kc_q      <= 2'd0;
          if (!last_col) begin
            state_q   <= S_MUL;
            col_q     <= col_q + 4'd1;
            base_q    <= base_q + 8'd1;
            pix_idx_q <= base_q + 8'd1;
          end else if (!last_row) begin
            state_q   <= S_MUL;
            col_q     <= 4'd0;
            row_q     <= row_q + 4'd1;
            base_q    <= base_q + 8'd3;
            pix_idx_q <= base_q + 8'd3;
          end else begin
            state_q   <= S_FINISH;
          end
        end

        S_FINISH: begin
          state_q <= S_IDLE;
        end

        default: begin
          state_q <= S_IDLE;
        end
      endcase
    end
  end

  assign o_img_idx  = pix_idx_q;
  assign o_ker_idx  = tap_q;
  assign o_out_we   = (state_q == S_WRITE);
  assign o_out_idx  = out_idx_q;
  assign o_out_data = acc_q;
  assign o_finish   = (state_q == S_FINISH);

endmodule
