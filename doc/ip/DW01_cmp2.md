# DW01_cmp2 — two-function comparator (LT/GE or LE/GT)

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_cmp2.v` (no internal helpers) |
| ChipWare | none (no `CW_cmp2` is publicly listed, so none is provided) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_cmp2_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Compares `A` and `B`, unsigned (`TC` = 0) or two's complement (`TC` = 1). `LEQ` selects which pair of relations the two outputs report: `LEQ` = 0 gives `LT_LE = A < B`, `GE_GT = A >= B`; `LEQ` = 1 gives `LT_LE = A <= B`, `GE_GT = A > B`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | first operand |
| `B` | input | `width` | second operand |
| `LEQ` | input | 1 | relation select (see Behaviour) |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `LT_LE` | output | 1 | A < B (`LEQ` = 0) or A <= B (`LEQ` = 1) |
| `GE_GT` | output | 1 | A >= B (`LEQ` = 0) or A > B (`LEQ` = 1) |

## Behaviour

- `LEQ` encoding: `LEQ` = 0: `LT_LE` = A<B, `GE_GT` = A>=B; `LEQ` = 1: A<=B / A>B (library-defined).
- `GE_GT` is always the complement of `LT_LE`.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational: one less-than comparison (signed or unsigned), ORed with equality when `LEQ` = 1; `GE_GT = ~LT_LE`.

## Verification

- Spec check: `DW01_cmp2_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=1 | PROVEN | PASS / PASS | 6 / 40.0 um^2 |
| width=8 | PROVEN | PASS / PASS | 25 / 138.9 um^2 |
| width=32 | PROVEN | PASS / PASS | 84 / 490.5 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- Spec: `DW01_cmp2` width=8, "LEQ ignored" (`lt | (LEQ & (A == B))` -> `lt | (A == B)`) — caught.

## Example

```verilog
DW01_cmp2 #(.width(8)) u0 (.A(a), .B(b), .LEQ(leq), .TC(tc), .LT_LE(lt_le), .GE_GT(ge_gt));
```
