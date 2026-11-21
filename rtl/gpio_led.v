// ---------------------------------------------------------------------------
// Module   : gpio_led
// Function : MMIO group 0 register block. GPIO_IN (offset 0, RO): 32 pins
//            through a 2-FF synchronizer. LED_OUT (offset 1, RW): 32-bit
//            register driving o_led, full-word write (no byte enable).
//            Other offsets read 0 with o_hit = 0; writes ignored.
// Spec     : doc/spec/architecture/gpio_led_spec.md
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module gpio_led (
  input  wire        i_clk,
  input  wire        i_reset,
  input  wire        i_we,
  input  wire [5:0]  i_off,
  input  wire [31:0] i_wdata,
  output wire [31:0] o_rdata,
  output wire        o_hit,
  input  wire [31:0] i_gpio_pins,
  output wire [31:0] o_led
);

  localparam OFF_GPIO_IN = 6'd0;
  localparam OFF_LED_OUT = 6'd1;

  reg  [31:0] sync1;     // first synchronizer stage (used nowhere else)
  reg  [31:0] sync2;     // synchronized pins = GPIO_IN
  reg  [31:0] led_out;   // LED_OUT register

  wire        led_we;

  assign led_we = i_we & (i_off == OFF_LED_OUT);

  // 2-FF synchronizer: a pin change at cycle t is readable from t + 2
  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      sync1 <= 32'h0000_0000;
      sync2 <= 32'h0000_0000;
    end else begin
      sync1 <= i_gpio_pins;
      sync2 <= sync1;
    end
  end

  // LED_OUT: stores all 32 bits
  always @(posedge i_clk or posedge i_reset) begin
    if (i_reset) begin
      led_out <= 32'h0000_0000;
    end else if (led_we) begin
      led_out <= i_wdata;
    end
  end

  // Read mux and hit
  assign o_rdata = (i_off == OFF_GPIO_IN) ? sync2   :
                   (i_off == OFF_LED_OUT) ? led_out :
                                            32'h0000_0000;
  assign o_hit   = (i_off <= OFF_LED_OUT);
  assign o_led   = led_out;

endmodule
