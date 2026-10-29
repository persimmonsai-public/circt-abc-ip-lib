# DW_norm — normalization of a fractional input

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_norm.v` (self-contained, no helpers) |
| ChipWare | [CW_norm](CW_norm.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_norm_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Searches the top `srch_wind` bits of `a` for the leading 1, shifts `a` left so
that 1 reaches the MSB (`b = a << s`), and adjusts an exponent by the shift:
`exp_adj = exp_offset + s` (`exp_ctr = 0`) or `exp_offset − s`
(`exp_ctr = 1`), mod 2^exp_width. `no_detect` flags a window with no 1 and
`ovfl` flags an exponent that does not fit.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` and `b` |
| `srch_wind` | 8 | number of top bits searched (RTL comment: `srch_wind >= 2`) |
| `exp_width` | 4 | width of `exp_offset` and `exp_adj` |
| `exp_ctr` | 0 | 0 = `exp_offset + s`, 1 = `exp_offset − s` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | input fraction |
| `exp_offset` | input | `exp_width` | exponent offset (unsigned) |
| `no_detect` | output | 1 | no 1 in the search window |
| `ovfl` | output | 1 | exact `exp_adj` does not fit `exp_width` bits |
| `b` | output | `a_width` | normalized `a` |
| `exp_adj` | output | `exp_width` | adjusted exponent |

## Behaviour

- Leading 1 at bit i (within the window): s = a_width − 1 − i, `no_detect = 0`.
- No 1 in the window (library-defined): `no_detect = 1` and s = `srch_wind − 1` (the largest shift the window allows).
- `exp_adj` = `exp_offset + s` (`exp_ctr = 0`) or `exp_offset − s` (`exp_ctr = 1`), `exp_offset` unsigned, mod 2^exp_width (library-defined).
- `ovfl` (library-defined): the exact value does not fit `exp_width` unsigned bits (carry out for `exp_ctr = 0`, negative for `exp_ctr = 1`).

## Implementation

- A loop over the window (highest 1 wins) gives s; `b = a << s`; the exponent is computed one bit wider than needed and `ovfl` is the OR of the extra bits.

## Verification

- Spec: `DW_norm_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, srch_wind=8, exp_width=4, exp_ctr=0 | PROVEN | PASS / PASS | 49 / 291.5 um² |
| a_width=16, srch_wind=5, exp_width=4, exp_ctr=1 | PROVEN | PASS / PASS | 69 / 447.9 um² |
| a_width=12, srch_wind=12, exp_width=3, exp_ctr=0 | PROVEN | PASS / PASS | 75 / 528.0 um² |
| a_width=32, srch_wind=16, exp_width=6, exp_ctr=1 | PROVEN | PASS / PASS | 179 / 1442.6 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_norm.v` | no-detect shift off by one (`srch_wind - 1` → `srch_wind - 2`) | a_width=16, srch_wind=5, exp_width=4, exp_ctr=1 | caught |

## Example

```verilog
DW_norm #(.a_width(8), .srch_wind(8), .exp_width(4), .exp_ctr(0))
  u0 (.a(a), .exp_offset(exp_offset), .no_detect(no_detect), .ovfl(ovfl),
      .b(b), .exp_adj(exp_adj));
```
