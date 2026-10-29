# DW01_addsub — adder/subtractor with carry/borrow in and out

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_addsub.v` (no internal helpers) |
| ChipWare | [CW_addsub](CW_addsub.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_addsub_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

`ADD_SUB` = 0 computes `{CO, SUM} = A + B + CI` (CO is carry-out). `ADD_SUB` = 1 computes `{CO, SUM} = A - B - CI`, with `CI` a borrow-in and `CO` a borrow-out.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | first operand |
| `B` | input | `width` | second operand |
| `CI` | input | 1 | carry in (add) / borrow in (subtract) |
| `ADD_SUB` | input | 1 | 0 = add, 1 = subtract |
| `SUM` | output | `width` | sum or difference, low `width` bits |
| `CO` | output | 1 | carry out (add) / borrow out (subtract) |

## Behaviour

- `ADD_SUB` encoding: 0 = add, 1 = subtract (library-defined; matches ChipWare's `SUB`).
- Subtract mode: `CI` = borrow-in, `CO` = borrow-out, both active high; `CO` = 1 exactly when `A < B + CI` as unsigned numbers (library-defined, as checked by `DW01_addsub_chk`).
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- One adder: subtraction is `A + ~B + 1 - CI` (B and CI inverted when `ADD_SUB` = 1), and the carry is inverted back into a borrow.

## Verification

- Spec check: `DW01_addsub_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 42 / 330.3 um^2 |
| width=32 | PROVEN | PASS / PASS | 283 / 1830.5 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_addsub #(.width(8)) u0 (.A(a), .B(b), .CI(ci), .ADD_SUB(add_sub), .SUM(sum), .CO(co));
```
