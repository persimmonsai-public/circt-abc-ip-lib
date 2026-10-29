# DW02_sum — vector adder (sum of num_inputs words)

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW02_sum.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_sum_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Adds the `num_inputs` words packed in `INPUT` (word i is `INPUT[i*input_width +: input_width]`) and returns the sum modulo 2^`input_width`. There is no ChipWare wrapper: `CW_sum` has a `TC` input and an independent output width `wZ`, so it is implemented natively with its own spec checker (see the family page).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `num_inputs` | 8 | number of words to add |
| `input_width` | 8 | width of each word and of `SUM` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `INPUT` | input | `num_inputs*input_width` | packed input words |
| `SUM` | output | `input_width` | sum of the words, mod 2^`input_width` |

## Behaviour

- The sum wraps: carries out of bit `input_width-1` are dropped.
- Signedness: not a parameter; a modular sum is the same for unsigned and two's complement words.

## Implementation

- A behavioural loop of `num_inputs` additions; the adder structure is left to the synthesis flow (not specified in the RTL).

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW02_sum_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The 8x16 config fell back to random simulation (SIM_PASS) after the SAT timeout.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| num_inputs=4, input_width=8 | PROVEN | PASS / PASS | 74 / 596.8 um^2 |
| num_inputs=8, input_width=16 | SIM_PASS | PASS / PASS | 381 / 3296.9 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW02_sum #(.num_inputs(4), .input_width(8)) u0 (.INPUT(in_words), .SUM(sum));
```
