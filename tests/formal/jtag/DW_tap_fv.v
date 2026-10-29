// Formal harness: DW_tap with its port-level properties (multiclock).
module DW_tap_fv #(parameter width = 2, parameter id = 0, parameter version = 0,
                   parameter part = 0, parameter man_num = 0, parameter sync_mode = 0,
                   parameter tst_mode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val, input test);
  wire clock_dr, shift_dr, update_dr, tdo, tdo_en, extest, samp_load, sync_capture_en, sync_update_dr;
  wire [15:0] tap_state; wire [width-1:0] instructions;
  DW_tap #(width, id, version, part, man_num, sync_mode, tst_mode) dut (
    .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so), .bypass_sel(bypass_sel),
    .sentinel_val(sentinel_val), .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr),
    .tdo(tdo), .tdo_en(tdo_en), .tap_state(tap_state), .extest(extest), .samp_load(samp_load),
    .instructions(instructions), .sync_capture_en(sync_capture_en), .sync_update_dr(sync_update_dr),
    .test(test));
  DW_tap_props #(width, id, version, part, man_num, sync_mode, tst_mode) props (
    .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so), .bypass_sel(bypass_sel),
    .sentinel_val(sentinel_val), .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr),
    .tdo(tdo), .tdo_en(tdo_en), .tap_state(tap_state), .extest(extest), .samp_load(samp_load),
    .instructions(instructions), .sync_capture_en(sync_capture_en), .sync_update_dr(sync_update_dr));
endmodule
