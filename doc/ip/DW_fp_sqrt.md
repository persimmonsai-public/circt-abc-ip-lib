# DW_fp_sqrt — IEEE 754 floating-point square root, z = sqrt(a)

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_sqrt.v` plus `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fp_isqrt_n`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | [CW_fp_sqrt](CW_fp_sqrt.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sqrt_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = sqrt(a) on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits, correctly rounded by `rnd`, with an 8-bit
`status`. sqrt(-0) = -0; any other negative input gives NaN with invalid.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | accepted; 0 behaves like 1 (library-defined) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | operand |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | sqrt(a) |
| `status` | output | 8 | status flags |

## Behaviour

- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny (after rounding),
  4 huge, 5 inexact; bits 6 and 7 are 0. Semantics library-defined.
- sqrt(±0) = ±0 (the input is passed through, with the zero flag);
  sqrt(+inf) = +inf with the infinity flag.
- Any negative nonzero input, including -inf, gives the canonical quiet NaN
  with invalid. A NaN input gives the canonical qNaN (invalid only for an
  sNaN).
- Special results get only zero/infinity and invalid, never tiny, huge or
  inexact.
- `ieee_compliance = 0` behaves like 1 (library-defined).

## Implementation

- Normalize the operand, make the unbiased exponent even (an odd exponent
  doubles the radicand), take the integer square root of the scaled
  significand with a remainder sticky bit (`cip_fp_isqrt_n`: radix-2 SRT
  square root with a carry-save residual, overlapped digit selection and
  on-the-fly root conversion, for the normalized radicand this module always
  gives it; a root of P+1 bits), round in `cip_fp_rnd`.
- The result is never subnormal and never overflows when bias >= sig_width + 5
  (fp16, bfloat16, fp32, fp64): the rounder is then built without its
  subnormal shift and overflow logic (`NOEXC`).
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.sqrt`
  (`tests/fp/fpref.py`, integer square root with the inexact case placed
  strictly between two integers). Exhaustive at (2, 3), (3, 4), fp16 and
  bfloat16; 60,000 directed + random vectors at fp32.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 232 / 1385.1 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 302 / 1801.7 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 809 / 5173.7 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 610 / 3761.1 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2665 / 17224.0 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - `DW_fp_sqrt` (3, 4), `DW_fp_sqrt.v`: odd exponent not compensated
    (caught).
  - Shared `cip_fp_rnd.v` bugs (RNE ties, tininess before rounding, rnd = 4),
    run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_sqrt #(.sig_width(23), .exp_width(8), .ieee_compliance(0)) u0 (
  .a(a), .rnd(rnd), .z(z), .status(status));
```
