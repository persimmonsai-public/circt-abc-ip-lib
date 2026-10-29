# DW_pricod — priority coder

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_pricod.v` (self-contained, no helpers) |
| ChipWare | [CW_pricod](CW_pricod.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_pricod_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Marks the most significant 1 of `a` with a one-hot `cod` and flags `a == 0`
on `zero`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | input word |
| `cod` | output | `a_width` | one-hot of the most significant 1 |
| `zero` | output | 1 | `a == 0` |

## Behaviour

- `cod` = one-hot of the most significant 1 of `a`; `cod = 0` when `a == 0`.
- `zero = (a == 0)`.

## Implementation

- A ripple "some higher bit is set" chain from the MSB: `cod[i] = a[i] & ~h[i+1]`.

## Verification

- Spec: `DW_pricod_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8 | PROVEN | PASS / PASS | 13 / 73.8 um² |
| a_width=13 | PROVEN | PASS / PASS | 21 / 130.1 um² |
| a_width=32 | PROVEN | PASS / PASS | 57 / 364.1 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_pricod.v`.

## Example

```verilog
DW_pricod #(.a_width(8)) u0 (.a(a), .cod(cod), .zero(zero));
```
