# DW_inc_gray — Gray code incrementer

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_inc_gray.v` |
| ChipWare | [CW_inc_gray](CW_inc_gray.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_inc_gray_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Increments a Gray-coded value: `z = gray(bin(a) + ci)`. With `ci = 0` the output equals the input; with `ci = 1` it is the next Gray code, wrapping from the last code back to zero.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | word width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `width` | Gray-coded input |
| `ci` | input | 1 | carry in (increment when 1) |
| `z` | output | `width` | Gray-coded result |

## Behaviour

- The increment wraps modulo 2^`width`.
- No library-defined choices beyond the formula.

## Implementation

- Gray to binary (XOR reductions), binary add of `ci`, binary to Gray.
- Also instantiated by `DW_cntr_gray`.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_inc_gray_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The checker decodes `a` and `z` to binary and requires `bin(z) == bin(a) + ci`.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 27 / 224.0 um^2 |
| width=16 | PROVEN | PASS / PASS | 53 / 506.7 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW_inc_gray #(.width(8)) u0 (.a(gray), .ci(1'b1), .z(gray_next));
```
