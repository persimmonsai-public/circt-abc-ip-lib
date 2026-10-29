# DW_fp_mult — IEEE 754 floating-point multiplier, z = a * b

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_mult.v` plus `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | [CW_fp_mult](CW_fp_mult.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_mult_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a * b on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits, correctly rounded by `rnd`, and reports an
8-bit `status`. Subnormal inputs and outputs, NaNs, infinities and signed
zeros follow IEEE 754.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | accepted; 0 behaves like 1 (library-defined) |
| `en_ubr_flag` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | operand |
| `b` | input | `sig_width+exp_width+1` | operand |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | a * b |
| `status` | output | 8 | status flags |

## Behaviour

- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact;
  bits 6 and 7 are 0. Semantics library-defined.
- Tininess is detected after rounding (library-defined).
- NaN results are the canonical quiet NaN; sNaN operands raise invalid,
  qNaN operands do not. 0 * inf gives NaN with invalid.
- inf * finite nonzero gives inf with the product sign.
- Overflow gives ±inf or ±MaxNorm by mode, as for the whole family.
- Special results get only the zero/infinity flag and invalid, never tiny,
  huge or inexact.
- `ieee_compliance = 0` behaves like 1; `en_ubr_flag` is accepted and
  ignored (library-defined).

## Implementation

- Normalize subnormal operands (`cip_fp_norm`), full P x P significand
  product (P = sig_width + 1), one-bit normalize, round once in
  `cip_fp_rnd`.
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.mult`
  (`tests/fp/fpref.py`); exhaustive at (2, 3) and (3, 4), 60,000 directed +
  random vectors otherwise. Every bit of `z` and `status` compared.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 267 / 1545.2 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 372 / 2277.2 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1159 / 7681.1 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 786 / 5207.5 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 3878 / 26325.2 um² |
| sig_width=3, exp_width=4, ieee_compliance=0 | PROVEN | PASS / PASS | 372 / 2277.2 um² |

  The fp16, bfloat16 and fp32 configurations are `sim_only` (gate-level
  simulation instead of SAT).
- Planted bugs (`tests/controls.d/fp.yaml`):
  - `DW_fp_mult` (2, 3), `cip_fp_rnd.v`: tininess detected before rounding
    (caught).
  - Other `cip_fp_rnd.v` bugs, run on `DW_fp_add`: RNE ties round down;
    rnd = 4 behaves like nearest-even.

## Example

```verilog
DW_fp_mult #(.sig_width(23), .exp_width(8), .ieee_compliance(0), .en_ubr_flag(0)) u0 (
  .a(a), .b(b), .rnd(rnd), .z(z), .status(status));
```
