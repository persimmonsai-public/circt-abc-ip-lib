# DW_lod — leading-one detector

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_lod.v` plus `rtl/dw/DW_lzd.v` |
| ChipWare | [CW_lod](CW_lod.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lod_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Counts the leading ones of `a` (from the MSB) into `enc`, and marks the most
significant 0 of `a` with a one-hot `dec`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | input word |
| `dec` | output | `a_width` | one-hot marker of the most significant 0 |
| `enc` | output | `$clog2(a_width)+1` (declared `[$clog2(a_width):0]`) | number of leading ones |

## Behaviour

- `enc` = number of leading ones of `a`; `dec` = one-hot of the most significant 0.
- `a` all ones (library-defined, the same choice as DW_lzd for `a = 0`): `enc` = all ones, `dec = 0`.

## Implementation

- `DW_lzd` applied to `~a`.

## Verification

- Spec: `DW_lod_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8 | PROVEN | PASS / PASS | 27 / 133.9 um² |
| a_width=12 | PROVEN | PASS / PASS | 43 / 237.7 um² |
| a_width=32 | PROVEN | PASS / PASS | 129 / 671.9 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_lod.v` or `DW_lzd.v`.

## Example

```verilog
DW_lod #(.a_width(8)) u0 (.a(a), .dec(dec), .enc(enc));
```
