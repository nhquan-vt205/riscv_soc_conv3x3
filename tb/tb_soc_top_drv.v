// ---------------------------------------------------------------------------
// Module   : tb_soc_top_drv
// Role     : Driver of the only DUT input besides clock/reset: i_gpio_pins
//            (only driver). Changes are applied at posedge + #1.
// Ports    : clk (from u_clk_rst); drives gpio_pins.
// Callers  : tb_soc_top sequence tasks (idle, set_gpio).
// Logs     : [DRIVE] i_gpio_pins: old -> new (real changes only).
// ---------------------------------------------------------------------------
module tb_soc_top_drv (
  input  wire        clk,
  output reg  [31:0] gpio_pins
);

  initial begin
    gpio_pins = 32'h0000_0000;
  end

  task idle;
    begin
      gpio_pins = 32'h0000_0000;
    end
  endtask

  task set_gpio(input [31:0] value);
    reg [8*320-1:0] text;
    begin
      @(posedge clk);
      #1;
      if (value !== gpio_pins) begin
        $sformat(text, "i_gpio_pins: 0x%h -> 0x%h", gpio_pins, value);
        gpio_pins = value;
        tb_soc_top.u_log.info($time, "DRIVE", text);
      end
    end
  endtask

endmodule
