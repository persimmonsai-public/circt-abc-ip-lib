# DW_rash — arithmetic shifter, right-shift oriented

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_rash.v` |
| ChipWare | [CW_rash](CW_rash.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_rash_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Shifts `A` right by `SH` places, the mirror of `DW01_ash`. With `DATA_TC = 1` the vacated bits fill with `A`'s sign. With `SH_TC = 1`, `SH` is two's complement and a negative `SH` shifts left by -`SH` with zero fill.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 8 | width of `A` and `B` |
| `SH_width` | 3 | width of `SH` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | data |
| `DATA_TC` | input | 1 | 1 = `A` is two's complement (sign fill on right shifts) |
| `SH` | input | `SH_width` | shift amount |
| `SH_TC` | input | 1 | 1 = `SH` is two's complement |
| `B` | output | `A_width` | shifted result |

## Behaviour

- Library-defined, negative `SH`: `SH_TC = 1` and `SH < 0` shifts the other way (left, zero fill).
- Library-defined: right shifts fill with `A`'s sign when `DATA_TC = 1`, zeros otherwise.
- A shift by `A_width` or more leaves only fill bits (right) or zero (left).
- Bring-up bug (`doc/status.md`): a shift of 2·`A_width` or more used to return 0 instead of the sign fill. Fixed; the configs `A_width=4, SH_width=5` and `A_width=8, SH_width=6` reach that case and are in the manifest.

## Implementation

- Magnitude of `SH` computed once, then a right shift of `{fill, A}` or a left shift of `A`, selected by the sign of `SH`.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_rash_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The checker shifts one place at a time, |`SH`| times.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, SH_width=3 | PROVEN | PASS / PASS | 44 / 347.8 um^2 |
| A_width=32, SH_width=5 | PROVEN | PASS / PASS | 367 / 3093.0 um^2 |
| A_width=4, SH_width=5 | PROVEN | PASS / PASS | 22 / 131.4 um^2 |
| A_width=8, SH_width=6 | PROVEN | PASS / PASS | 56 / 426.7 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW_rash #(.A_width(8), .SH_width(3)) u0 (
  .A(a), .DATA_TC(data_tc), .SH(sh), .SH_TC(sh_tc), .B(b));
```
