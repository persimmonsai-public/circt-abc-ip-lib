# DW01_sub — subtractor with borrow in/out

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_sub.v` (no internal helpers) |
| ChipWare | [CW_sub](CW_sub.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_sub_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `{CO, DIFF} = A - B - CI` on unsigned `width`-bit operands. `CI` is a borrow-in and `CO` a borrow-out, both active high: `CO` = 1 exactly when `A < B + CI` as unsigned numbers.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | minuend |
| `B` | input | `width` | subtrahend |
| `CI` | input | 1 | borrow in (active high) |
| `DIFF` | output | `width` | difference, low `width` bits |
| `CO` | output | 1 | borrow out (active high) |

## Behaviour

- CI/CO polarity: `CI` = borrow-in, `CO` = borrow-out, both active high (library-defined).
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- A single Verilog subtraction; the adder architecture is chosen by the flow.

## Verification

- Spec check: `DW01_sub_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 33 / 245.2 um^2 |
| width=32 | PROVEN | PASS / PASS | 161 / 1008.5 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_sub #(.width(8)) u0 (.A(a), .B(b), .CI(ci), .DIFF(diff), .CO(co));
```
