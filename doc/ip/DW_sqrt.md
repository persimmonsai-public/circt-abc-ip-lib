# DW_sqrt — combinational integer square root

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_sqrt.v` |
| ChipWare | [CW_sqrt](CW_sqrt.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_sqrt_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `root = floor(sqrt(a))` for a `width`-bit input; the root has `(width+1)/2` bits. With `tc_mode = 1` the input is two's complement.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | width of `a` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement input |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | radicand |
| `root` | output | `(width+1)/2` | floor of the square root |

## Behaviour

- Library-defined: with `tc_mode = 1` and a negative `a`, the root of |`a`| is returned (the public material does not say what a negative input gives).

## Implementation

- Digit-by-digit restoring square root: one trial-subtract row per root bit, input padded to an even width.
- Also instantiated by `DW_sqrt_pipe`, `DW_lp_piped_sqrt`.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_sqrt_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`); the width=32 config is `sim_only`. The checker requires `root^2 <= |a| < (root+1)^2`.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, tc_mode=0 | PROVEN | PASS / PASS | 22 / 121.4 um^2 |
| width=9, tc_mode=1 | PROVEN | PASS / PASS | 44 / 299.0 um^2 |
| width=16, tc_mode=0 | PROVEN | PASS / PASS | 170 / 1036.0 um^2 |
| width=32, tc_mode=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 605 / 4050.1 um^2 |

Planted bugs (`flow/controls.py`):

- `DW_sqrt.v`, config width=8, tc_mode=0: trial subtrahend `{q[i], 2'b01}` changed to `{q[i], 2'b11}` ("wrong trial subtrahend").

## Example

```verilog
DW_sqrt #(.width(8), .tc_mode(0)) u0 (.a(a), .root(root));
```
