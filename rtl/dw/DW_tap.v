// DW_tap -- IEEE 1149.1 TAP controller with instruction, bypass and
// optional (id = 1) device-identification registers. Behaviour:
// cip_tap.v. Instruction opcodes (library-defined except BYPASS and
// EXTEST, which 1149.1 fixes): EXTEST = all zeros, IDCODE = 1,
// SAMPLE/PRELOAD = 2, BYPASS = all ones; extest / samp_load decode the
// current instruction.
//   The identification register captures {version, part, man_num, 1}.
//   sync_mode is accepted and ignored: every register is clocked by tck,
//   and clock_dr / update_dr and sync_capture_en / sync_update_dr are all
//   provided. tst_mode and test are accepted and ignored.
module DW_tap #(parameter width = 2, parameter id = 0, parameter version = 0,
                parameter part = 0, parameter man_num = 0, parameter sync_mode = 0,
                parameter tst_mode = 1) (
  input              tck,
  input              trst_n,
  input              tms,
  input              tdi,
  input              so,
  input              bypass_sel,
  input  [width-2:0] sentinel_val,
  output             clock_dr,
  output             shift_dr,
  output             update_dr,
  output             tdo,
  output             tdo_en,
  output [15:0]      tap_state,
  output             extest,
  output             samp_load,
  output [width-1:0] instructions,
  output             sync_capture_en,
  output             sync_update_dr,
  input              test
);
  localparam [3:0]  VER = version;
  localparam [15:0] PRT = part;
  localparam [10:0] MAN = man_num;
  cip_tap #(width, id, 1) u_tap (
    .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so), .bypass_sel(bypass_sel),
    .sentinel_val(sentinel_val), .dev_id_sel(1'b0), .id_val({VER, PRT, MAN, 1'b1}),
    .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr), .tdo(tdo),
    .tdo_en(tdo_en), .tap_state(tap_state), .instructions(instructions),
    .sync_capture_en(sync_capture_en), .sync_update_dr(sync_update_dr));
  localparam [width-1:0] SAMPLE = 2;
  assign extest    = (instructions == {width{1'b0}});
  assign samp_load = (instructions == SAMPLE);
endmodule
