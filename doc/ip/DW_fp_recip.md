# DW_fp_recip — IEEE 754 floating-point reciprocal, z = 1 / a

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_recip.v` plus `DW_fp_div`, `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fp_divq`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | [CW_fp_recip](CW_fp_recip.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_recip_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = 1 / a on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits, correctly rounded by `rnd`, with an 8-bit
`status`. It behaves exactly like `DW_fp_div` with a dividend of 1.0.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | passed to `DW_fp_div`; 0 behaves like 1 (library-defined) |
| `faithful_round` | 0 | accepted and ignored: the result is always correctly rounded |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | operand |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | 1 / a |
| `status` | output | 8 | status flags |

## Behaviour

- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny (after rounding),
  4 huge, 5 inexact, 6 = 0, 7 divide by zero. Semantics library-defined.
- 1/±0 gives ±inf with status[7] (divide by zero) and infinity
  (library-defined, as for `DW_fp_div`).
- NaN results are the canonical quiet NaN; an sNaN operand raises invalid.
- Overflow gives ±inf or ±MaxNorm by mode, as for the whole family.
- Results that are special because the operand is special get only the
  zero/infinity flag and invalid (and status[7] for 1/0).
- `faithful_round` is accepted and ignored; results are always correctly
  rounded, which is also faithful (library-defined).

## Implementation

- `DW_fp_div`'s datapath with the dividend fixed at 1.0: SRT significand
  division (carry-save remainder, overlapped digit selection) with a remainder
  sticky bit (`cip_fp_divq`), round in `cip_fp_rnd`.
- A subnormal a is normalized by at most three positions (three or more
  leading zeros overflow whatever the significand), and the rounder's
  subnormal shift covers at most two positions (1/a > 2^-(bias+1)).
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.recip`
  (`tests/fp/fpref.py`). Exhaustive at (2, 3), (3, 4), fp16 and bfloat16
  (fp16: all 65,536 inputs × 8 rnd = 524,288 vectors); 60,000 directed +
  random vectors at fp32.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 313 / 1845.5 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 457 / 2832.7 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1442 / 9073.7 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 982 / 6278.5 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 4939 / 32054.5 um² |

- Planted bugs (`tests/controls.d/fp.yaml`): none target `DW_fp_recip`
  directly. Files it uses: `DW_fp_div.v` (division remainder dropped from
  sticky, run on `DW_fp_div`); `cip_fp_rnd.v` (RNE ties, tininess before
  rounding, rnd = 4), run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_recip #(.sig_width(23), .exp_width(8), .ieee_compliance(0), .faithful_round(0)) u0 (
  .a(a), .rnd(rnd), .z(z), .status(status));
```
