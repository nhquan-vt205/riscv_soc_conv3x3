// Testbench file list, paths relative to sim/. Lines containing // are comments.
// Component modules tb/tb_<m>_<role>.v of every testbench, grouped by branch
// like rtl.f, then the testbench top of the selected test (TB_NAME is
// exported by the Makefile).

// --- conv_mmio ---
../tb/tb_conv_mmio_log.v
../tb/tb_conv_mmio_clk_rst.v
../tb/tb_conv_mmio_drv.v
../tb/tb_conv_mmio_mon.v
../tb/tb_conv_mmio_model.v
../tb/tb_conv_mmio_chk.v

// --- main ---
../tb/tb_soc_top_log.v
../tb/tb_soc_top_clk_rst.v
../tb/tb_soc_top_drv.v
../tb/tb_soc_top_mon.v
../tb/tb_soc_top_model.v
../tb/tb_soc_top_chk.v
../tb/tb_soc_top_acc.v

../tb/${TB_NAME}.v
