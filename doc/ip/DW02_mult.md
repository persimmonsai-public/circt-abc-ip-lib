# DW02_mult — multiplier (unsigned or two's complement)

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW02_mult.v` (no internal helpers) |
| ChipWare | [CW_mult](CW_mult.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_mult_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes the full product `PRODUCT = A * B`. `TC` = 1 treats both operands as two's complement, `TC` = 0 as unsigned.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | `8` | width of `A` |
| `B_width` | `8` | width of `B` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | multiplicand |
| `B` | input | `B_width` | multiplier |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `PRODUCT` | output | `A_width+B_width` | full product |

## Behaviour

- The product is exact in both modes (`A_width+B_width` bits).
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Operands sign- or zero-extended to `A_width+B_width` bits and multiplied, truncated to that width; the multiplier structure is left to circt-abc.

## Verification

- Spec check: `DW02_mult_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`, sim_only: A_width=16, B_width=16.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, B_width=8 | PROVEN | PASS / PASS | 397 / 2781.4 um^2 |
| A_width=6, B_width=10 | PROVEN | PASS / PASS | 418 / 3046.7 um^2 |
| A_width=16, B_width=16 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1787 / 12748.5 um^2 |

`SKIPPED/SIM_PASS`: the 16x16 configuration is `sim_only`, so formal equivalence was skipped and the netlist was checked by gate-level random simulation only.

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW02_mult #(.A_width(8), .B_width(8)) u0 (.A(a), .B(b), .TC(tc), .PRODUCT(product));
```
