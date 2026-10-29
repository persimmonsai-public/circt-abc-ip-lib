# DW01_bsh — barrel shifter (rotate left)

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_bsh.v` (no internal helpers) |
| ChipWare | [CW_bsh](CW_bsh.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_bsh_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Rotates `A` left by `SH` positions, mod `A_width`: `B = A` rotated left by `SH`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | `8` | data width |
| `SH_width` | `3` | shift-amount width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | data |
| `SH` | input | `SH_width` | rotate amount (unsigned) |
| `B` | output | `A_width` | rotated data |

## Behaviour

- Direction: rotate left (library-defined; confirmed for `CW_bsh`).
- Rotate amounts of `A_width` or more wrap mod `A_width`.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Log-depth rotator: stage k rotates by 2^k mod `A_width` when `SH[k]` is set (`SH_width` stages of 2:1 muxes).

## Verification

- Spec check: `DW01_bsh_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `shift`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, SH_width=3 | PROVEN | PASS / PASS | 17 / 270.3 um^2 |
| A_width=12, SH_width=4 | PROVEN | PASS / PASS | 37 / 510.5 um^2 |
| A_width=32, SH_width=5 | PROVEN | PASS / PASS | 97 / 1801.7 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_bsh #(.A_width(8), .SH_width(3)) u0 (.A(a), .SH(sh), .B(b));
```
