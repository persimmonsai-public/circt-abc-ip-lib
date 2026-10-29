# DW_lsd — leading-signs detector

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_lsd.v` (self-contained, no helpers) |
| ChipWare | [CW_lsd](CW_lsd.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lsd_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Counts the sign bits of the two's complement word `a` that precede its least
significant sign bit: `enc` = (length of the run of bits equal to `a`'s MSB)
− 1, which is the left shift that normalizes `a`. `dec` marks the least
significant sign bit with a one-hot word.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | two's complement input |
| `enc` | output | `(a_width > 1) ? $clog2(a_width) : 1` | leading sign bits − 1 |
| `dec` | output | `a_width` | one-hot of the last sign bit |

## Behaviour

- `enc` = (run of MSB-equal bits) − 1; all bits equal gives `a_width − 1`.
- `dec` (library-defined: the public material says only "decoded value"): one-hot of the least significant sign bit, bit `a_width − 1 − enc`.

## Implementation

- An ascending loop over adjacent bit pairs; the highest position where `a[i] != a[i+1]` sets `enc` and `dec`.

## Verification

- Spec: `DW_lsd_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8 | PROVEN | PASS / PASS | 28 / 153.9 um² |
| a_width=13 | PROVEN | PASS / PASS | 51 / 316.6 um² |
| a_width=32 | PROVEN | PASS / PASS | 150 / 888.4 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_lsd.v` | counts the last sign bit too (`a_width - 2 - i` → `a_width - 1 - i`) | a_width=13 | caught |

## Example

```verilog
DW_lsd #(.a_width(8)) u0 (.a(a), .enc(enc), .dec(dec));
```
