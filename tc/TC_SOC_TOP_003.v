// ---------------------------------------------------------------------------
// Test case : TC_SOC_TOP_003
// Objective : Program C (3x3 convolution on the CONV accelerator) on soc_top
//             with a random 16x16 image and the fixed Laplacian
//             kernel [[-1,-1,-1],[-1,8,-1],[-1,-1,-1]] (third kernel, negative taps) (sim/script/soc_top_gen_vectors.py).
//             Included in tb_soc_top as run_test.v; stimulus only.
// ---------------------------------------------------------------------------
initial begin
  init_test("TC_SOC_TOP_003", "Program C, random 16x16 IMG, Laplacian K");
  u_log.item("Accelerated convolution on soc_top");
  begin : img_16x16_lap
    u_log.sub1("IMG 16x16, random IMG (u8), Laplacian K (s8)");
    u_log.goal("C, status word, o_led and accelerator metrics match the model");
    reset_dut("../software/build/impl_c.hex", "../doc/database/input/TC_SOC_TOP_003/dmem.hex");
    run_to_halt;
  end
  end_test;
end
