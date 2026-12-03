# DW_tap_uc — IEEE 1149.1 TAP controller with user-programmable identification register

[Index](README.md) · [Family: JTAG: TAP controllers and boundary-scan cells](../families/jtag.md)

| | |
|---|---|
| Family | jtag |
| RTL | `rtl/dw/DW_tap_uc.v` plus `cip_tap` (`rtl/dw/cip_tap.v`) |
| ChipWare | none (CW_tap_uc is not provided: the ChipWare table gives `sentinel_val` as width−2 bits, the DW template width−1, which has no bits at the legal width 2) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_tap_uc_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

The same IEEE 1149.1 TAP controller as [DW_tap](DW_tap.md) (state machine,
instruction, bypass and optional 32-bit identification registers, control
of external data registers), but with a configurable IDCODE opcode
(`idcode_opcode`) and an identification value that can come from ports:
either a full 32-bit `user_code_val`, or the version, part and
manufacturer fields each taken from its port or its parameter. The
identification register can also be selected by `device_id_sel`. There are
no `extest` / `samp_load` outputs.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 2 | instruction register width |
| `id` | 0 | 1: include the 32-bit identification register; 0: none (IDCODE selects bypass) |
| `idcode_opcode` | 1 | IDCODE instruction opcode |
| `version` | 0 | version field [31:28] used when `ver_sel` = 0 |
| `part` | 0 | part-number field [27:12] used when `part_num_sel` = 0 |
| `man_num` | 0 | manufacturer field [11:1] used when `mnfr_id_sel` = 0 |
| `sync_mode` | 0 | accepted and ignored |
| `tst_mode` | 1 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `tck` | input | 1 | test clock |
| `trst_n` | input | 1 | asynchronous test reset, active low; forces Test-Logic-Reset |
| `tms` | input | 1 | test mode select |
| `tdi` | input | 1 | test data in |
| `so` | input | 1 | serial output of the external data register |
| `bypass_sel` | input | 1 | 1: select the bypass register regardless of the instruction |
| `sentinel_val` | input | `width-1` (`[width-2:0]`) | value captured in the upper instruction-register bits in Capture-IR (bit 0 unused) |
| `device_id_sel` | input | 1 | 1: select the identification register (when `id` = 1 and bypass is not selected) |
| `user_code_sel` | input | 1 | 1: identification value = `user_code_val` |
| `user_code_val` | input | 32 | full user identification value |
| `ver` | input | 4 | version field used when `ver_sel` = 1 |
| `ver_sel` | input | 1 | version source: 1 = `ver`, 0 = parameter `version` |
| `part_num` | input | 16 | part-number field used when `part_num_sel` = 1 |
| `part_num_sel` | input | 1 | part-number source: 1 = `part_num`, 0 = parameter `part` |
| `mnfr_id` | input | 11 | manufacturer field used when `mnfr_id_sel` = 1 |
| `mnfr_id_sel` | input | 1 | manufacturer source: 1 = `mnfr_id`, 0 = parameter `man_num` |
| `clock_dr` | output | 1 | DR clock: tck in Capture-DR and Shift-DR, held high otherwise |
| `shift_dr` | output | 1 | 1 in Shift-DR |
| `update_dr` | output | 1 | 1 in Update-DR while tck is low |
| `tdo` | output | 1 | test data out (falling edge of tck) |
| `tdo_en` | output | 1 | tdo output enable: 1 in Shift-IR / Shift-DR |
| `tap_state` | output | 16 | one-hot TAP state |
| `instructions` | output | `width` | current (parallel) instruction |
| `sync_capture_en` | output | 1 | 1 in Capture-DR |
| `sync_update_dr` | output | 1 | 1 in Update-DR |
| `test` | input | 1 | accepted and ignored |

## Behaviour

- State machine, `tap_state` one-hot encoding, instruction register, `tdo` / `tdo_en` timing and DR control signals: as [DW_tap](DW_tap.md) (all from `cip_tap.v`; library-defined where the family page says so).
- Opcodes (library-defined): IDCODE = `idcode_opcode`, BYPASS = all ones. Test-Logic-Reset and `trst_n` load IDCODE (`id` = 1) or BYPASS.
- Data register selection, first match (library-defined): `bypass_sel` = 1 or BYPASS → bypass (captures 0); `id` = 1 and (IDCODE or `device_id_sel` = 1) → 32-bit identification register; IDCODE with `id` = 0 → bypass; anything else → the external register on `so`.
- Identification value (library-defined): `user_code_sel` = 1 → `user_code_val`; otherwise {`ver_sel ? ver : version`, `part_num_sel ? part_num : part`, `mnfr_id_sel ? mnfr_id : man_num`, 1}. It is captured in Capture-DR, so the ports are sampled then.
- `tdo` is undefined while `tdo_en` = 0 (library-defined).
- `sync_mode`, `tst_mode`, `test`: accepted and ignored (library-defined).
- `idcode_opcode` equal to the BYPASS opcode, or outside `width` bits: not specified.

## Implementation

- `DW_tap_uc` builds the 32-bit identification value combinationally from the `_sel` multiplexers and instantiates `cip_tap #(width, id, idcode_opcode)` with `dev_id_sel` = `device_id_sel`.
- `cip_tap`: 4-bit binary state register, rising-edge state / instruction-shift / bypass / identification registers, falling-edge `instructions`, `tdo`, `tdo_en`.

## Verification

- Spec check: hook `mem:spec` (`flow/hooks/mem.py`, phased stimulus) compares the RTL cycle by cycle with `DW_tap_uc_ref` in `tests/spec/jtag_ref.v` (transition-table state machine, loop-shifted bit arrays).
- Manifest (`tests/manifest.d/jtag.yaml`): clock `tck`, reset `trst_n`; bias `tms` 0.3, `bypass_sel` 0.15, `device_id_sel` 0.2, `user_code_sel` 0.3, `ver_sel` / `part_num_sel` / `mnfr_id_sel` 0.5, `test` 0.0, plus the same two variants as DW_tap with `tms` 0.05 (long scans: the version field is bits 31–28, which `tms` 0.3 almost never shifts out) and 0.45 (IR scans); `x_sticky` 0.01 on `user_code_val`, `ver`, `part_num`, `mnfr_id`, `sentinel_val`; `tdo` don't-care while `!tdo_en`; coverage on `tdo_en`, `shift_dr`, `update_dr`, `sync_update_dr`.

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=2, id=1, idcode_opcode=1, version=3, part=4660, man_num=291, sync_mode=0, tst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 263 / 2229.6 um² |
| width=3, id=1, idcode_opcode=6, version=0, part=0, man_num=0, sync_mode=1, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 208 / 2212.1 um² |
| width=4, id=0, idcode_opcode=2, version=0, part=0, man_num=0, sync_mode=0, tst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 79 / 735.7 um² |

Planted bugs (`tests/controls.d/jtag.yaml`), all in the shared `cip_tap.v`; the spec check must fail:

| target | change | what |
|---|---|---|
| DW_tap_uc (width=3, id=1, idcode_opcode=6, ...) | `idr <= {tdi, idr[31:1]};` → `idr <= {idr[30:0], tdi};` | identification register shifts MSB first |
| DW_tap (width=3, id=1, ...) | `EX2DR: nx = tms ? UPDR  : SHDR;` → `... : PSDR;` | Exit2-DR returns to Pause-DR instead of Shift-DR (shared file) |
| DW_tap (width=2, id=0, ...) | `else if (st == UPIR) ir <= ir_sr;` → `st == EX1IR` | instruction updated in Exit1-IR (shared file) |

### Formal (phase 2)

- Properties: `tests/formal/jtag/DW_tap_uc_props.v` (port level, from the contract), harness `tests/formal/jtag/DW_tap_uc_fv.v`, settings `tests/formal/jtag/DW_tap_uc.formal.yaml`.
- What they check: everything DW_tap's properties check (tap_state one-hot and following the IEEE 1149.1 table; five TMS = 1 edges reach Test-Logic-Reset; Shift-IR shifts out 1 then 0 first; instructions change only on a falling edge in Update-IR, or to IDCODE = `idcode_opcode` (id = 1) / BYPASS in Test-Logic-Reset; tdo_en only in Shift-IR/Shift-DR and only on falling edges; the bypass register captures 0 and delays tdi by one edge), plus: the instruction loaded in Update-IR is the last `width` bits shifted in on tdi; the external register path (tdo = so); shift_dr, clock_dr, update_dr, sync_capture_en, sync_update_dr against the state; and the identification register: selected by IDCODE or device_id_sel (id = 1, bypass not selected), captures user_code_val when user_code_sel, else {ver_sel ? ver : version, part_num_sel ? part_num : part, mnfr_id_sel ? mnfr_id : man_num, 1}, and shifts it out on tdo LSB first with tdi entering at bit 31 (a 32-bit ghost copy, tracked while the register stays selected from Capture-DR on). Runs with `multiclock on` (falling-edge registers).
- Configurations: every manifest configuration: width 2 (IDCODE 1, parameter fields), width 3 (IDCODE 6), width 4 with id = 0.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_tap_uc`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 7, from `tests/controls.d/jtag.yaml`: identification register shifts MSB first; from `tests/controls.d/formal_jtag.yaml`: user_code_sel ignored, ver_sel swapped, identification LSB not 1, device_id_sel ignored, update_dr not gated by tck low, external path returns tdi instead of so — all caught.

## Example

```verilog
DW_tap_uc #(.width(2), .id(1), .idcode_opcode(1), .version(3), .part(4660),
            .man_num(291), .sync_mode(0), .tst_mode(1)) u0 (
  .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so),
  .bypass_sel(bypass_sel), .sentinel_val(sentinel_val),
  .device_id_sel(device_id_sel), .user_code_sel(user_code_sel),
  .user_code_val(user_code_val), .ver(ver), .ver_sel(ver_sel),
  .part_num(part_num), .part_num_sel(part_num_sel),
  .mnfr_id(mnfr_id), .mnfr_id_sel(mnfr_id_sel),
  .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr),
  .tdo(tdo), .tdo_en(tdo_en), .tap_state(tap_state),
  .instructions(instructions),
  .sync_capture_en(sync_capture_en), .sync_update_dr(sync_update_dr),
  .test(1'b0));
```
