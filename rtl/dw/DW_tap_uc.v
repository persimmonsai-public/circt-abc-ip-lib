// DW_tap_uc -- IEEE 1149.1 TAP controller with a user-programmable
// identification register. Behaviour: cip_tap.v, with IDCODE =
// idcode_opcode and BYPASS = all ones.
//   The identification register is selected by the IDCODE instruction or
//   by device_id_sel = 1 (id = 1, bypass_sel = 0) and captures
//   user_code_val when user_code_sel = 1, otherwise
//   {ver_sel ? ver : version, part_num_sel ? part_num : part,
//    mnfr_id_sel ? mnfr_id : man_num, 1}.
//   sync_mode, tst_mode and test are accepted and ignored (see DW_tap).
module DW_tap_uc #(parameter width = 2, parameter id = 0, parameter idcode_opcode = 1,
                   parameter version = 0, parameter part = 0, parameter man_num = 0,
                   parameter sync_mode = 0, parameter tst_mode = 1) (
  input              tck,
  input              trst_n,
  input              tms,
  input              tdi,
  input              so,
  input              bypass_sel,
  input  [width-2:0] sentinel_val,
  input              device_id_sel,
  input              user_code_sel,
  input  [31:0]      user_code_val,
  input  [3:0]       ver,
  input              ver_sel,
  input  [15:0]      part_num,
  input              part_num_sel,
  input  [10:0]      mnfr_id,
  input              mnfr_id_sel,
  output             clock_dr,
  output             shift_dr,
  output             update_dr,
  output             tdo,
  output             tdo_en,
  output [15:0]      tap_state,
  output [width-1:0] instructions,
  output             sync_capture_en,
  output             sync_update_dr,
  input              test
);
  localparam [3:0]  VER = version;
  localparam [15:0] PRT = part;
  localparam [10:0] MAN = man_num;
  wire [31:0] idv = user_code_sel ? user_code_val
                  : {ver_sel ? ver : VER, part_num_sel ? part_num : PRT,
                     mnfr_id_sel ? mnfr_id : MAN, 1'b1};
  cip_tap #(width, id, idcode_opcode) u_tap (
    .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so), .bypass_sel(bypass_sel),
    .sentinel_val(sentinel_val), .dev_id_sel(device_id_sel), .id_val(idv),
    .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr), .tdo(tdo),
    .tdo_en(tdo_en), .tap_state(tap_state), .instructions(instructions),
    .sync_capture_en(sync_capture_en), .sync_update_dr(sync_update_dr));
endmodule
