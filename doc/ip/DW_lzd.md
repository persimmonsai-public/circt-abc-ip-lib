# DW_lzd — leading-zero detector (count and one-hot)

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_lzd.v` |
| ChipWare | [CW_lzd](CW_lzd.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lzd_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Counts the leading zeros of `a` from the MSB (`enc`) and marks the most significant 1 with a one-hot vector (`dec`).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | input word |
| `dec` | output | `a_width` | one-hot marker of the most significant 1 (all zero if `a == 0`) |
| `enc` | output | `$clog2(a_width)+1` | number of leading zeros |

## Behaviour

- Library-defined, `a = 0`: `enc` = all ones, `dec` = 0 (not specified publicly).

## Implementation

- Behavioural priority loop from the LSB up, so the most significant 1 wins.
- Also instantiated by `DW_lod`.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_lzd_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`).
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8 | PROVEN | PASS / PASS | 20 / 103.8 um^2 |
| a_width=12 | PROVEN | PASS / PASS | 32 / 192.7 um^2 |
| a_width=32 | PROVEN | PASS / PASS | 100 / 546.8 um^2 |

Planted bugs (`flow/controls.py`):

- `DW_lzd.v`, config a_width=12: initial `e = {EW{1'b1}};` changed to `e = {EW{1'b0}};` ("all-zero encoding").

## Example

```verilog
DW_lzd #(.a_width(8)) u0 (.a(a), .dec(dec), .enc(enc));
```
