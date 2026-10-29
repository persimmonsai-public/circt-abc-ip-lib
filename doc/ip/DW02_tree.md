# DW02_tree — Wallace-tree compressor to a carry-save pair

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW02_tree.v` |
| ChipWare | [CW_tree](CW_tree.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_tree_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Reduces the `num_inputs` words packed in `INPUT` to two words `OUT0` and `OUT1` whose sum equals the sum of the inputs modulo 2^`input_width`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `num_inputs` | 8 | number of input words |
| `input_width` | 8 | width of each word and of the outputs |
| `verif_en` | 1 | only affects vendor simulation models; accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `INPUT` | input | `num_inputs*input_width` | packed input words (word i at `INPUT[i*input_width +: input_width]`) |
| `OUT0` | output | `input_width` | partial sum (sum vector) |
| `OUT1` | output | `input_width` | partial sum (carry vector) |

## Behaviour

- Only `OUT0 + OUT1` (mod 2^`input_width`) is specified and checked; which valid (`OUT0`, `OUT1`) pair comes out is implementation defined (library-defined: carry-save reduction by rows of 3:2 compressors).
- With `num_inputs = 1`, `OUT0` = the input and `OUT1` = 0 (read from the RTL's initial row; no manifest config exercises it).

## Implementation

- `num_inputs-1` rows of 3:2 compressors in a linear chain (not a balanced tree), each folding one more input word into the (sum, carry) pair; the carry is shifted left by one each row.
- No final carry-propagate adder.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW02_tree_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The checker compares `OUT0 + OUT1` with the modular sum of the words.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| num_inputs=4, input_width=8 | PROVEN | PASS / PASS | 64 / 505.5 um^2 |
| num_inputs=8, input_width=16 | PROVEN | PASS / PASS | 233 / 3258.1 um^2 |

Planted bugs (`flow/controls.py`):

- `DW02_tree.v`, config num_inputs=4, input_width=8: `assign c[i] = maj << 1;` changed to `maj << 2` ("carry weight").

## Example

```verilog
DW02_tree #(.num_inputs(4), .input_width(8)) u0 (.INPUT(in_words), .OUT0(out0), .OUT1(out1));
```
