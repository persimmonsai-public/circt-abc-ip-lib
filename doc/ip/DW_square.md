# DW_square — squarer

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_square.v` |
| ChipWare | [CW_square](CW_square.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_square_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `square = a * a` at `2*width` bits. `tc = 1` treats `a` as two's complement.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | operand |
| `tc` | input | 1 | 0 = unsigned, 1 = two's complement |
| `square` | output | `2*width` | `a * a` |

## Behaviour

- The result always fits `2*width` bits; no library-defined choices.

## Implementation

- `a` sign-extended (when `tc = 1`) to `2*width` bits and multiplied by itself with `*`; the multiplier structure is left to the synthesis flow (not specified in the RTL).

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_square_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`); the width=16 config is `sim_only`. The checker compares with `$signed(a) * $signed(a)` or `a * a`.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 227 / 1516.5 um^2 |
| width=16 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1490 / 10881.7 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW_square #(.width(8)) u0 (.a(a), .tc(tc), .square(sq));
```
