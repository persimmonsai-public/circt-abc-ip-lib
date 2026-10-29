# DW_gray2bin — Gray code to binary converter

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_gray2bin.v` |
| ChipWare | [CW_gray2bin](CW_gray2bin.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_gray2bin_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Converts a `width`-bit reflected Gray code value to binary: `b[i] = ^g[width-1:i]` (XOR of all Gray bits at and above i).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | word width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `g` | input | `width` | Gray-coded input |
| `b` | output | `width` | binary output |

## Behaviour

- Fully defined by the formula; no library-defined choices.

## Implementation

- One XOR reduction per output bit (`^(g >> i)`) in the RTL; any sharing between bits is left to synthesis.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_gray2bin_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The checker uses the inverse property: `b ^ (b >> 1)` must equal `g`.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 9 / 108.9 um^2 |
| width=32 | PROVEN | PASS / PASS | 37 / 503.0 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW_gray2bin #(.width(8)) u0 (.g(gray), .b(bin));
```
