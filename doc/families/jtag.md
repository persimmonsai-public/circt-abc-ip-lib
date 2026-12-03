# JTAG family: TAP controllers and boundary-scan cells

Files: `rtl/dw/` (`cip_tap.v` is the shared TAP), ChipWare wrappers from
`rtl/cw/tables/jtag.py`. Checks: `tests/spec/jtag_ref.v` (reference
models), `tests/manifest.d/jtag.yaml`, `tests/controls.d/jtag.yaml`. The
spec checks use the memory family's phased-stimulus hook
(`flow/hooks/mem.py`): the TAP has falling-edge registers, and phased
stimulus keeps input changes away from every `tck` edge.

## Interface sources

Every DesignWare name below was confirmed from its public instantiation
template, `https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`.
Port descriptions and the ChipWare names come from the chisel-chipware
tables (`chipware/src/CW_<name>.scala`, Apache-2.0). Behaviour comes from
IEEE 1149.1 (the TAP state machine, the instruction-register capture
value, the BYPASS and EXTEST opcodes, the BC_n cell types), and from this
library where the standard leaves a choice.

| block | template | ChipWare |
|---|---|---|
| DW_tap | `DW_tap_inst.v` | CW_tap (wrapper; no `tst_mode` parameter) |
| DW_tap_uc | `DW_tap_uc_inst.v` | not provided: the ChipWare table gives `sentinel_val` as width−2 bits (the DW template: width−1), which has no bits at the legal width 2 |
| DW_bc_1, _2, _3, _4, _5, _7, _8, _9, _10 | `DW_bc_<n>_inst.v` | CW_bc_<n> (wrappers) |

## Library-defined behaviour

| block | where IEEE 1149.1 / the public material is silent | this library |
|---|---|---|
| DW_tap, DW_tap_uc | tap_state encoding | one-hot, bit = the standard's example state code: Exit2-DR 0, Exit1-DR 1, Shift-DR 2, Pause-DR 3, Select-IR-Scan 4, Update-DR 5, Capture-DR 6, Select-DR-Scan 7, Exit2-IR 8, Exit1-IR 9, Shift-IR 10, Pause-IR 11, Run-Test/Idle 12, Update-IR 13, Capture-IR 14, Test-Logic-Reset 15 |
| DW_tap, DW_tap_uc | instruction register | Capture-IR loads {sentinel_val[width−2:1], 0, 1} (the standard's fixed 01 in the two LSBs; sentinel_val[0] is unused); Shift-IR shifts tdi in at the MSB; `instructions` updates on the falling edge of tck in Update-IR; Test-Logic-Reset and trst_n load IDCODE (id = 1) or BYPASS |
| DW_tap | opcodes | EXTEST = all zeros and BYPASS = all ones (fixed by 1149.1); IDCODE = 1 and SAMPLE/PRELOAD = 2 (this library's). `extest` and `samp_load` decode the current instruction |
| DW_tap_uc | opcodes | IDCODE = `idcode_opcode`, BYPASS = all ones |
| DW_tap, DW_tap_uc | data register selection | first match: bypass_sel = 1 or BYPASS → the 1-bit bypass register (captures 0); id = 1 and (IDCODE or, for DW_tap_uc, device_id_sel = 1) → the 32-bit identification register; IDCODE with id = 0 → bypass; anything else → the external register on `so` |
| DW_tap | identification value | {version[3:0], part[15:0], man_num[10:0], 1} |
| DW_tap_uc | identification value | user_code_sel = 1: user_code_val; otherwise each field from its port when its `_sel` is 1, from the parameter when 0 |
| DW_tap, DW_tap_uc | bypass and identification registers while not selected | they hold: only the selected data register captures in Capture-DR and shifts in Shift-DR (IEEE 1149.1 defines the selected register's actions only). Checked by the formal properties (phase 2) |
| DW_tap, DW_tap_uc | tdo | tdo and tdo_en change on the falling edge of tck; tdo_en = 1 in Shift-IR / Shift-DR; tdo is the selected register's LSB and is undefined while tdo_en = 0 |
| DW_tap, DW_tap_uc | DR control | shift_dr = Shift-DR; clock_dr = tck, held high outside Capture-DR and Shift-DR; update_dr = Update-DR while tck is low; sync_capture_en = Capture-DR and sync_update_dr = Update-DR (for data registers clocked by tck with enables) |
| DW_tap, DW_tap_uc | sync_mode, tst_mode, test | accepted and ignored: all registers here are clocked by tck, and both the asynchronous (clock_dr, update_dr) and the synchronous (sync_*) controls are always provided |
| DW_bc_\* | common | the capture/shift flop (so) loads on the rising capture_clk edge while capture_en = 0 (active low, as the ChipWare table says): si when shift_dr = 1, else the cell's capture value. The update flop loads it on the rising update_clk edge while update_en = 1. No reset |
| DW_bc_1 | capture, output | captures data_in; data_out = mode ? update : data_in |
| DW_bc_2 | capture, output | captures its own data_out (after the mode mux); data_out = mode ? update : data_in |
| DW_bc_3 | capture, output | no update stage: captures data_in; data_out = mode ? capture/shift flop : data_in |
| DW_bc_4 | capture, output | observe only: captures data_in; data_out = data_in |
| DW_bc_5 | capture, output | captures data_out while intest = 1, data_in otherwise; data_out = mode ? update : data_in |
| DW_bc_7 | capture, outputs | captures output_data while control_out = 1 (the pin is driven), pin_input otherwise; data_out = mode1 ? update : output_data; ic_input = mode2 ? update : pin_input |
| DW_bc_8 | capture, outputs | captures pin_input; data_out = mode ? update : output_data; ic_input = pin_input |
| DW_bc_9 | capture, output | captures output_data (mode1 = 1) or pin_input (0); data_out = mode2 ? update : output_data |
| DW_bc_10 | capture, output | captures pin_input; data_out = mode ? update : output_data |

## Verification

Regressed 2026-10-28 (results on each block's page). `jtag_ref.v` drives the state machine from a
transition table filled at time 0 and shifts bit arrays with loops; the
cells share one model with the capture source and output muxes as case
statements on the cell number. Manifest: DW_tap at instruction widths 2,
3 and 4 with and without the identification register, DW_tap_uc with
parameter, port and user-code identification values, each cell with its
two clocks; `tms` is biased to 0.3 so the random walk reaches the shift
states. Planted bugs: 3 TAP and 3 cell mutations. Everything elaborates
cleanly in Icarus, Verilator and circt-verilog.

## Not implemented

- `DW_bc_6` has no public template.
- CW_tap_uc (see Interface sources).
