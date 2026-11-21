// Paths relative to sim/. Implementation C RTL (CPU and platform reused from A).
// --- CPU (single-cycle RV32I, reused unchanged from Implementation A) ---
../rtl/fa_1.v
../rtl/fa_32.v
../rtl/shift_1.v
../rtl/shift_2.v
../rtl/shift_4.v
../rtl/shift_8.v
../rtl/shift_16.v
../rtl/rev_32.v
../rtl/barrel_shift_32.v
../rtl/alu.v
../rtl/BRC.v
../rtl/decoder5to32.v
../rtl/reg_1.v
../rtl/reg_32.v
../rtl/reg_32x32.v
../rtl/mux32_1.v
../rtl/regfile.v
../rtl/immgen.v
../rtl/controlunit.v
../rtl/mux2_1.v
../rtl/pc_reg.v
../rtl/mux4to1.v
../rtl/lsu.v
../rtl/single_cycle.v
// --- Platform (reused unchanged from Implementation A) ---
../rtl/imem.v
../rtl/dmem.v
../rtl/mmio_decoder.v
../rtl/gpio_led.v

// --- conv_mmio ---
// --- C accelerator ---
../rtl/ctrl_status.v
../rtl/mul_core.v
../rtl/conv_core.v
../rtl/conv_mmio.v

// --- main ---
// --- SoC top (adapted from A: CONV slot enabled) ---
../rtl/soc_top.v
