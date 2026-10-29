# DW_decode_en — binary decoder with enable

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_decode_en.v` (self-contained, no helpers) |
| ChipWare | [CW_decode_en](CW_decode_en.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_decode_en_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Decodes the `width`-bit binary value `a` into a one-hot `b` of 2^width bits
(`b[a] = 1`) when `en = 1`; `b = 0` when `en = 0`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 3 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `en` | input | 1 | enable |
| `a` | input | `width` | binary input |
| `b` | output | `1<<width` | one-hot output |

## Behaviour

- `en = 1`: `b` is one-hot with bit `a` set.
- `en = 0`: `b = 0`.

## Implementation

- `en` placed at bit 0 of a 2^width-bit word and shifted left by `a`.

## Verification

- Spec: `DW_decode_en_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=3 | PROVEN | PASS / PASS | 9 / 77.6 um² |
| width=6 | PROVEN | PASS / PASS | 81 / 376.6 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_decode_en.v`.

## Example

```verilog
DW_decode_en #(.width(3)) u0 (.en(en), .a(a), .b(b));
```
