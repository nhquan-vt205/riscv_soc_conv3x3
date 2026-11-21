// ---------------------------------------------------------------------------
// Test case : TC_SOC_TOP_001
// Objective : Program C (3x3 convolution on the CONV accelerator) on soc_top
//             with a random 8x8 image and random kernel (sim/script/soc_top_gen_vectors.py).
//             Same dmem.hex as Implementation A TC_SOC_TOP_001.
//             Included in tb_soc_top as run_test.v; stimulus only.
// ---------------------------------------------------------------------------
initial begin
  init_test("TC_SOC_TOP_001", "Program C, random 8x8 IMG and 3x3 K");
  u_log.item("Accelerated convolution on soc_top");
  begin : img_8x8
    u_log.sub1("IMG 8x8, random IMG (u8) and K (s8)");
    u_log.goal("C, status word, o_led and accelerator metrics match the model");
    reset_dut("../software/build/impl_c.hex", "../doc/database/input/TC_SOC_TOP_001/dmem.hex");
    run_to_halt;
  end
  end_test;
end
