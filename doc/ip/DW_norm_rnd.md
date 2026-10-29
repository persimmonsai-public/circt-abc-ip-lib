# DW_norm_rnd — normalization and rounding

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_norm_rnd.v` (self-contained, no helpers) |
| ChipWare | none (no CW_norm_rnd is listed in the ChipWare tables) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_norm_rnd_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Normalizes `a_mag` as DW_norm does, keeps the top `b_width` bits as `b` and
rounds them using a guard bit and a sticky bit (which includes `sticky_bit`)
under one of the `rnd_mode` rounding modes, and adjusts a position/exponent
`pos` by the shift. Everything beyond the port list is library-defined.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 16 | width of `a_mag` |
| `srch_wind` | 4 | number of top bits searched for the leading 1 (RTL comment: `srch_wind >= 2`) |
| `exp_width` | 4 | width of `pos_offset` and `pos` |
| `b_width` | 10 | width of `b`; 2 <= b_width <= a_width |
| `exp_ctr` | 0 | 0 = `pos_offset + s − c`, 1 = `pos_offset − s + c` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a_mag` | input | `a_width` | magnitude to normalize |
| `pos_offset` | input | `exp_width` | position offset (unsigned) |
| `sticky_bit` | input | 1 | ORed into the sticky bit |
| `a_sign` | input | 1 | sign for directed rounding (1 = negative) |
| `rnd_mode` | input | 3 | rounding mode |
| `pos_err` | output | 1 | exact `pos` does not fit `exp_width` bits |
| `no_detect` | output | 1 | no 1 in the search window |
| `b` | output | `b_width` | normalized, rounded result |
| `pos` | output | `exp_width` | adjusted position |

## Behaviour

All library-defined:

- Normalization as DW_norm: shift s = distance of the leading 1 from the MSB within the top `srch_wind` bits, or `srch_wind − 1` with `no_detect = 1` when there is none. n = `a_mag << s`.
- `b` = top `b_width` bits of n, rounded. guard = the next bit of n; sticky = OR of the bits below it and `sticky_bit`.
- `rnd_mode`: 0 nearest-even, 1 toward zero, 2 toward +∞, 3 toward −∞, 4 nearest with ties away from zero, 5 away from zero, 6 and 7 as 0. The ±∞ direction uses `a_sign` (1 = negative).
- Rounding carry out of `b_width` bits: `b = 10…0` and the shift counts one less (c = 1).
- `pos` = `pos_offset + s − c` (`exp_ctr = 0`) or `pos_offset − s + c` (`exp_ctr = 1`), mod 2^exp_width; `pos_err` = the exact value does not fit `exp_width` unsigned bits.

## Implementation

- Window search loop for s, `a_mag << s`, an increment decided per `rnd_mode` from guard, sticky, the LSB and `a_sign`, and a position computed two bits wider than needed (`pos_err` = OR of the extra bits).

## Verification

- Spec: `DW_norm_rnd_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=16, srch_wind=4, exp_width=4, b_width=10, exp_ctr=0 | PROVEN | PASS / PASS | 99 / 635.6 um² |
| a_width=12, srch_wind=12, exp_width=5, b_width=12, exp_ctr=1 | PROVEN | PASS / PASS | 123 / 865.8 um² |
| a_width=10, srch_wind=6, exp_width=3, b_width=4, exp_ctr=1 | PROVEN | PASS / PASS | 78 / 466.7 um² |
| a_width=24, srch_wind=8, exp_width=5, b_width=16, exp_ctr=0 | PROVEN | PASS / PASS | 153 / 1143.6 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_norm_rnd.v` | nearest-even rounds ties up (`inc = guard`) | a_width=16, srch_wind=4, exp_width=4, b_width=10, exp_ctr=0 | caught |

## Example

```verilog
DW_norm_rnd #(.a_width(16), .srch_wind(4), .exp_width(4), .b_width(10), .exp_ctr(0))
  u0 (.a_mag(a_mag), .pos_offset(pos_offset), .sticky_bit(sticky_bit),
      .a_sign(a_sign), .rnd_mode(rnd_mode), .pos_err(pos_err),
      .no_detect(no_detect), .b(b), .pos(pos));
```
