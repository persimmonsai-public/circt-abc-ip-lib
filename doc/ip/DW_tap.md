# DW_tap — IEEE 1149.1 TAP controller with instruction, bypass and optional identification registers

[Index](README.md) · [Family: JTAG: TAP controllers and boundary-scan cells](../families/jtag.md)

| | |
|---|---|
| Family | jtag |
| RTL | `rtl/dw/DW_tap.v` plus `cip_tap` (`rtl/dw/cip_tap.v`) |
| ChipWare | [CW_tap](CW_tap.md) (wrapper; no `tst_mode` parameter) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_tap_inst.v (port descriptions from the chisel-chipware table `chipware/src/CW_tap.scala`) |
| Verification status | Regressed 2026-10-28 |

## Function

An IEEE 1149.1 test access port controller: the 16-state TAP state machine
driven by `tms` on `tck`, a `width`-bit instruction register, a 1-bit
bypass register and, when `id` = 1, a 32-bit device-identification
register. Other data registers live outside the block, are controlled
through `clock_dr` / `shift_dr` / `update_dr` (or the `sync_*` enables) and
return their serial output on `so`. `extest` and `samp_load` decode the
current instruction.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 2 | instruction register width |
| `id` | 0 | 1: include the 32-bit identification register; 0: none (IDCODE selects bypass) |
| `version` | 0 | identification version field, bits [31:28] |
| `part` | 0 | identification part-number field, bits [27:12] |
| `man_num` | 0 | identification manufacturer field, bits [11:1] |
| `sync_mode` | 0 | accepted and ignored (all registers are clocked by tck; both asynchronous and synchronous DR controls are always provided) |
| `tst_mode` | 1 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `tck` | input | 1 | test clock |
| `trst_n` | input | 1 | asynchronous test reset, active low; forces Test-Logic-Reset |
| `tms` | input | 1 | test mode select (state machine input) |
| `tdi` | input | 1 | test data in |
| `so` | input | 1 | serial output of the external data register selected by the current instruction |
| `bypass_sel` | input | 1 | 1: select the bypass register regardless of the instruction |
| `sentinel_val` | input | `width-1` (`[width-2:0]`) | value captured in the upper instruction-register bits in Capture-IR (bit 0 unused) |
| `clock_dr` | output | 1 | DR clock: tck in Capture-DR and Shift-DR, held high otherwise |
| `shift_dr` | output | 1 | 1 in Shift-DR |
| `update_dr` | output | 1 | 1 in Update-DR while tck is low |
| `tdo` | output | 1 | test data out (falling edge of tck) |
| `tdo_en` | output | 1 | tdo output enable: 1 in Shift-IR / Shift-DR |
| `tap_state` | output | 16 | one-hot TAP state |
| `extest` | output | 1 | current instruction is EXTEST (all zeros) |
| `samp_load` | output | 1 | current instruction is SAMPLE/PRELOAD (2) |
| `instructions` | output | `width` | current (parallel) instruction |
| `sync_capture_en` | output | 1 | 1 in Capture-DR (for tck-clocked data registers with enables) |
| `sync_update_dr` | output | 1 | 1 in Update-DR |
| `test` | input | 1 | accepted and ignored |

## Behaviour

- State machine: IEEE 1149.1, on the rising edge of `tck`; `trst_n` (asynchronous, active low) forces Test-Logic-Reset.
- `tap_state` encoding (library-defined): one-hot, bit = the standard's example state code: Exit2-DR 0, Exit1-DR 1, Shift-DR 2, Pause-DR 3, Select-IR-Scan 4, Update-DR 5, Capture-DR 6, Select-DR-Scan 7, Exit2-IR 8, Exit1-IR 9, Shift-IR 10, Pause-IR 11, Run-Test/Idle 12, Update-IR 13, Capture-IR 14, Test-Logic-Reset 15.
- Instruction register (library-defined): Capture-IR loads {`sentinel_val[width-2:1]`, 0, 1} (the standard's fixed 01 in the two LSBs; `sentinel_val[0]` is unused); Shift-IR shifts `tdi` in at the MSB (LSB out first); `instructions` updates on the falling edge of `tck` in Update-IR; Test-Logic-Reset and `trst_n` load IDCODE (`id` = 1) or BYPASS.
- Opcodes: EXTEST = all zeros and BYPASS = all ones (fixed by 1149.1); IDCODE = 1 and SAMPLE/PRELOAD = 2 (library-defined).
- Data register selection, first match (library-defined): `bypass_sel` = 1 or BYPASS → 1-bit bypass register (captures 0); `id` = 1 and IDCODE → 32-bit identification register; IDCODE with `id` = 0 → bypass; anything else → the external register on `so`.
- Identification value (library-defined): {`version[3:0]`, `part[15:0]`, `man_num[10:0]`, 1}; shifted out LSB first.
- `tdo` / `tdo_en` change on the falling edge of `tck`; `tdo_en` = 1 in Shift-IR / Shift-DR; `tdo` is the selected register's LSB (`so` for the external one) and is undefined while `tdo_en` = 0 (library-defined).
- DR control (library-defined): `shift_dr` = Shift-DR; `clock_dr` = `tck`, held high outside Capture-DR and Shift-DR; `update_dr` = Update-DR while `tck` is low; `sync_capture_en` = Capture-DR; `sync_update_dr` = Update-DR.
- `sync_mode`, `tst_mode`, `test`: accepted and ignored (library-defined).

## Implementation

- `DW_tap` instantiates `cip_tap #(width, id, 1)` (IDCODE opcode 1) with `dev_id_sel` tied to 0 and `id_val` = {version, part, man_num, 1}; `extest` / `samp_load` are compares on `instructions`.
- `cip_tap`: 4-bit binary state register with a case-statement next-state function; `tap_state` = `16'd1 << st`.
- Rising-edge registers: state, instruction shift register, bypass and identification registers. Falling-edge registers: `instructions`, `tdo`, `tdo_en`.
- `clock_dr` and `update_dr` are combinational gatings of `tck`.

## Verification

- Spec check: hook `mem:spec` (`flow/hooks/mem.py`, phased stimulus so `tck` edges never coincide with input changes, since the TAP has falling-edge registers) compares the RTL cycle by cycle with `DW_tap_ref` in `tests/spec/jtag_ref.v`. The reference drives the state machine from a transition table filled at time 0 and shifts bit arrays with loops.
- Manifest (`tests/manifest.d/jtag.yaml`): clock `tck`, reset `trst_n`; bias `tms` 0.3 (so the random walk reaches the shift states), `bypass_sel` 0.15, `test` 0.0, plus two variants with `tms` 0.05 (long scans, past the 32 identification bits) and 0.45 (IR scans: at width 4, `tms` 0.3 updates the instruction about 27 times in 20,000 cycles and never loads EXTEST or SAMPLE); `tdo` is don't-care while `!tdo_en`; coverage on `tdo_en`, `shift_dr`, `update_dr`, `sync_capture_en`, `extest`, `samp_load`.

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=2, id=0, version=0, part=0, man_num=0, sync_mode=0, tst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 73 / 604.3 um² |
| width=3, id=1, version=5, part=41394, man_num=1094, sync_mode=1, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 213 / 1943.1 um² |
| width=4, id=1, version=15, part=1, man_num=0, sync_mode=0, tst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 214 / 2010.7 um² |

Planted bugs (`tests/controls.d/jtag.yaml`), all in `cip_tap.v`; the spec check must fail:

| target | change | what |
|---|---|---|
| DW_tap (width=3, id=1, ...) | `EX2DR: nx = tms ? UPDR  : SHDR;` → `... : PSDR;` | Exit2-DR returns to Pause-DR instead of Shift-DR |
| DW_tap (width=2, id=0, ...) | `else if (st == UPIR) ir <= ir_sr;` → `st == EX1IR` | instruction updated in Exit1-IR |
| DW_tap_uc (width=3, id=1, idcode_opcode=6, ...) | `idr <= {tdi, idr[31:1]};` → `idr <= {idr[30:0], tdi};` | identification register shifts MSB first (shared file) |

### Formal (phase-0 pilot)

- Properties: `tests/formal/jtag/DW_tap_props.v` (port level, from the contract), harness `tests/formal/jtag/DW_tap_fv.v`.
- What they check: tap_state one-hot and following the IEEE 1149.1 table; five TMS = 1 edges reach Test-Logic-Reset; Shift-IR shifts out 1 then 0 first; instructions change only on a falling edge in Update-IR (or to IDCODE/BYPASS in Test-Logic-Reset); tdo_en only in Shift-IR/Shift-DR and only on falling edges; one-cycle bypass; extest/samp_load decode. Runs with `multiclock on` (falling-edge registers).
- Configurations: every manifest configuration: width 2, 3, 4; id 0 and 1.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_tap`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: Exit2-DR to Pause-DR, instruction updated in Exit1-IR, IR capture losing its 1, bypass never loaded — all caught.

## Example

```verilog
DW_tap #(.width(3), .id(1), .version(5), .part(41394), .man_num(1094),
         .sync_mode(1), .tst_mode(0)) u0 (
  .tck(tck), .trst_n(trst_n), .tms(tms), .tdi(tdi), .so(so),
  .bypass_sel(bypass_sel), .sentinel_val(sentinel_val),
  .clock_dr(clock_dr), .shift_dr(shift_dr), .update_dr(update_dr),
  .tdo(tdo), .tdo_en(tdo_en), .tap_state(tap_state),
  .extest(extest), .samp_load(samp_load), .instructions(instructions),
  .sync_capture_en(sync_capture_en), .sync_update_dr(sync_update_dr),
  .test(1'b0));
```
