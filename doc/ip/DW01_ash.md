# DW01_ash — arithmetic shifter with signed shift amount

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_ash.v` (no internal helpers) |
| ChipWare | [CW_ash](CW_ash.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_ash_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Shifts `A` left by `SH`. With `SH_TC` = 0, `SH` is unsigned and `B = A << SH`. With `SH_TC` = 1, `SH` is two's complement: a non-negative `SH` shifts left, a negative `SH` shifts right by `-SH`. Right shifts fill with `A`'s sign bit when `DATA_TC` = 1 and with zeros when `DATA_TC` = 0; left shifts always fill with zeros.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | `8` | data width |
| `SH_width` | `3` | shift-amount width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | data |
| `DATA_TC` | input | 1 | 1 = `A` is two's complement (sign fill on right shifts) |
| `SH` | input | `SH_width` | shift amount |
| `SH_TC` | input | 1 | 1 = `SH` is two's complement |
| `B` | output | `A_width` | shifted data |

## Behaviour

- Negative `SH` (`SH_TC` = 1): shifts the other way (right), filling with `A`'s sign when `DATA_TC` = 1 (library-defined).
- Shift distances of `A_width` or more leave only fill bits (zeros for left shifts; the fill value for right shifts).
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational: magnitude of `SH` computed, then either `A << mag` or a right shift of `{fill, A}`; structure left to ABC.

## Verification

- Spec check: `DW01_ash_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `shift`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, SH_width=3 | PROVEN | PASS / PASS | 40 / 325.3 um^2 |
| A_width=8, SH_width=4 | PROVEN | PASS / PASS | 45 / 290.3 um^2 |
| A_width=32, SH_width=5 | PROVEN | PASS / PASS | 339 / 3047.9 um^2 |
| A_width=4, SH_width=5 | PROVEN | PASS / PASS | 21 / 141.4 um^2 |
| A_width=8, SH_width=6 | PROVEN | PASS / PASS | 61 / 401.6 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_ash #(.A_width(8), .SH_width(3)) u0 (.A(a), .DATA_TC(data_tc), .SH(sh), .SH_TC(sh_tc), .B(b));
```
