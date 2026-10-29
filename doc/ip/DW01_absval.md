# DW01_absval — two's complement absolute value

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_absval.v` (no internal helpers) |
| ChipWare | [CW_absval](CW_absval.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_absval_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Returns the absolute value of the two's complement input `A`. The most negative value maps to itself, because its magnitude does not fit in `width` bits.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | word width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | two's complement operand |
| `ABSVAL` | output | `width` | \|A\| |

## Behaviour

- Most negative input (`{1'b1, {width-1{1'b0}}}`): returned unchanged (library-defined).
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational: `A[width-1] ? (~A + 1) : A`; circt-abc/ABC choose the structure.

## Verification

- Spec check: `DW01_absval_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 14 / 101.3 um^2 |
| width=32 | PROVEN | PASS / PASS | 79 / 536.8 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_absval #(.width(8)) u0 (.A(a), .ABSVAL(absval));
```
