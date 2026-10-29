# DW01_dec — decrementer

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_dec.v` (no internal helpers) |
| ChipWare | [CW_dec](CW_dec.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_dec_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `SUM = A - 1` mod 2^`width`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `8` | operand width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | operand |
| `SUM` | output | `width` | A - 1, wrapping (0 gives all ones) |

## Behaviour

- Wraps mod 2^`width`; there is no borrow output.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational `A - 1'b1`; structure left to the flow.

## Verification

- Spec check: `DW01_dec_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `arith`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 15 / 91.3 um^2 |
| width=32 | PROVEN | PASS / PASS | 79 / 486.7 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_dec #(.width(8)) u0 (.A(a), .SUM(sum));
```
