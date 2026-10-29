// Formal harness: DW_tap_uc with its port-level properties (multiclock).
module DW_tap_uc_fv #(parameter width = 2, parameter id = 0, parameter idcode_opcode = 1,
                      parameter version = 0, parameter part = 0, parameter man_num = 0,
                      parameter sync_mode = 0, parameter tst_mode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val,
  input device_id_sel, user_code_sel, input [31:0] user_code_val,
  input [3:0] ver, input ver_sel, input [15:0] part_num, input part_num_sel,
  input [10:0] mnfr_id, input mnfr_id_sel, input test);
  wire clock_dr, shift_dr, update_dr, tdo, tdo_en, sync_capture_en, sync_update_dr;
  wire [15:0] tap_state; wire [width-1:0] instructions;
  DW_tap_uc #(width, id, idcode_opcode, version, part, man_num, sync_mode, tst_mode) dut (
    .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so), .bypass_sel(bypass_sel),
    .sentinel_val(sentinel_val), .device_id_sel(device_id_sel), .user_code_sel(user_code_sel),
    .user_code_val(user_code_val), .ver(ver), .ver_sel(ver_sel), .part_num(part_num),
    .part_num_sel(part_num_sel), .mnfr_id(mnfr_id), .mnfr_id_sel(mnfr_id_sel),
    .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr), .tdo(tdo), .tdo_en(tdo_en),
    .tap_state(tap_state), .instructions(instructions), .sync_capture_en(sync_capture_en),
    .sync_update_dr(sync_update_dr), .test(test));
  DW_tap_uc_props #(width, id, idcode_opcode, version, part, man_num, sync_mode, tst_mode) props (
    .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so), .bypass_sel(bypass_sel),
    .sentinel_val(sentinel_val), .device_id_sel(device_id_sel), .user_code_sel(user_code_sel),
    .user_code_val(user_code_val), .ver(ver), .ver_sel(ver_sel), .part_num(part_num),
    .part_num_sel(part_num_sel), .mnfr_id(mnfr_id), .mnfr_id_sel(mnfr_id_sel),
    .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr), .tdo(tdo), .tdo_en(tdo_en),
    .tap_state(tap_state), .instructions(instructions), .sync_capture_en(sync_capture_en),
    .sync_update_dr(sync_update_dr));
endmodule
