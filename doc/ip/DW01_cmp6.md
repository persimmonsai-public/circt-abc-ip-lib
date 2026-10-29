# DW01_cmp6 — six-function comparator

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_cmp6.v` (no internal helpers) |
| ChipWare | [CW_cmp6](CW_cmp6.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_cmp6_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Compares `A` and `B`, unsigned (`TC` = 0) or two's complement (`TC` = 1), and reports all six relations: less than, greater than, equal, less or equal, greater or equal, not equal.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | first operand |
| `B` | input | `width` | second operand |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `LT` | output | 1 | A < B |
| `GT` | output | 1 | A > B |
| `EQ` | output | 1 | A == B |
| `LE` | output | 1 | A <= B |
| `GE` | output | 1 | A >= B |
| `NE` | output | 1 | A != B |

## Behaviour

- No library-defined choices are listed for this block on the family page.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational: one less-than and one equality comparison; the other four outputs are derived from them.

## Verification

- Spec check: `DW01_cmp6_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=1 | PROVEN | PASS / PASS | 11 / 62.6 um^2 |
| width=8 | PROVEN | PASS / PASS | 32 / 181.4 um^2 |
| width=32 | PROVEN | PASS / PASS | 102 / 574.3 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_cmp6 #(.width(8)) u0 (.A(a), .B(b), .TC(tc), .LT(lt), .GT(gt), .EQ(eq), .LE(le), .GE(ge), .NE(ne));
```
