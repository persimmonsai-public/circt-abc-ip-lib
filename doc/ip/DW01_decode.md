# DW01_decode — binary to one-hot decoder

[Index](README.md) · [Family: original blocks (Interface compatibility)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW01_decode.v` (no internal helpers) |
| ChipWare | [CW_decode](CW_decode.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW01_decode_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Decodes the `width`-bit binary input `A` to a 2^`width`-bit one-hot output: `B[A]` = 1, all other bits 0.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | `3` | input width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `width` | binary index |
| `B` | output | `(1<<width)` | one-hot output, bit `A` set |

## Behaviour

- Exactly one output bit is set for every input; there is no enable.
- Interface compatibility caveat: no vendor datasheet was available, so every library-defined choice is unconfirmed against the real component ([compatibility.md](../compatibility.md)).

## Implementation

- Combinational: a 1 shifted left by `A`.

## Verification

- Spec check: `DW01_decode_chk` in `tests/spec/comb_chk.v` recomputes the expected outputs independently of the RTL; `ok` is proven constant 1 over all inputs by Yosys `sat -prove` (`spec_job` in `flow/job.py`, 300 s solver timeout). Configurations listed under `sim_only` in the manifest, or whose proof times out, get 4000 random vectors instead.
- Every config is synthesized through circt-abc on sky130hd and nangate45, and the netlist is checked against the RTL (formal equivalence in `flow/equiv.py`; `sim_only` configurations skip the formal check, and any configuration whose formal verdict is not PASS is checked by gate-level random simulation instead; `synth_job` in `flow/job.py`).
- Manifest (`tests/manifest.yaml`): category `logic`, kind `comb`.

Results from the 2026-10-27 run (`results/summary.md`; `results/` is local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=3 | PROVEN | PASS / PASS | 9 / 60.1 um^2 |
| width=6 | PROVEN | PASS / PASS | 81 / 360.3 um^2 |

Planted bugs (`flow/controls.py`, `SPEC_BUGS` / `NETLIST_BUGS`):

- none target this block.

## Example

```verilog
DW01_decode #(.width(3)) u0 (.A(a), .B(b));
```
