# DW_minmax — minimum/maximum of num_inputs words with index

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_minmax.v` |
| ChipWare | [CW_minmax](CW_minmax.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_minmax_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Selects the minimum (`min_max = 0`) or maximum (`min_max = 1`) of the `num_inputs` words packed in `a` (word i is `a[i*width +: width]`), returning the word and its index. `tc = 1` compares the words as two's complement.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | width of each word |
| `num_inputs` | 4 | number of words |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `num_inputs*width` | packed input words |
| `tc` | input | 1 | 0 = unsigned, 1 = two's complement |
| `min_max` | input | 1 | 0 = minimum, 1 = maximum |
| `value` | output | `width` | selected word |
| `index` | output | `(num_inputs > 1) ? $clog2(num_inputs) : 1` | position of the selected word |

## Behaviour

- Library-defined, ties: the lowest index wins (not specified publicly).

## Implementation

- Linear scan: word 0 is the running candidate, each further word replaces it only if strictly better.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_minmax_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The checker requires `value` to be attained at `index`, by no earlier word, and to bound every word in the selected direction.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, num_inputs=4 | PROVEN | PASS / PASS | 127 / 810.8 um^2 |
| width=16, num_inputs=5 | PROVEN | PASS / PASS | 332 / 2158.3 um^2 |
| width=32, num_inputs=8 | PROVEN | PASS / PASS | 957 / 6155.9 um^2 |

Planted bugs (`flow/controls.py`):

- `DW_minmax.v`, config width=8, num_inputs=4: `(a[i*width +: width] > v)` changed to `>= v` ("tie goes to the highest index").

## Example

```verilog
DW_minmax #(.width(8), .num_inputs(4)) u0 (
  .a(words), .tc(tc), .min_max(min_max), .value(value), .index(index));
```
