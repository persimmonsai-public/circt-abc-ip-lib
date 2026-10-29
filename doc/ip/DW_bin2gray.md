# DW_bin2gray — binary to Gray code converter

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_bin2gray.v` |
| ChipWare | [CW_bin2gray](CW_bin2gray.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_bin2gray_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Converts a `width`-bit binary value to reflected Gray code: `g = b ^ (b >> 1)`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | word width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `b` | input | `width` | binary input |
| `g` | output | `width` | Gray-coded output |

## Behaviour

- Fully defined by the formula; no library-defined choices.

## Implementation

- `width-1` XOR gates.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_bin2gray_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`). The checker builds the expected value bit by bit (`g[i] = b[i] ^ b[i+1]`, MSB passed through).
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | PROVEN | PASS / PASS | 8 / 61.3 um^2 |
| width=32 | PROVEN | PASS / PASS | 32 / 271.5 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW_bin2gray #(.width(8)) u0 (.b(bin), .g(gray));
```
