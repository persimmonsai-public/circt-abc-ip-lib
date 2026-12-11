# DW_fp_invsqrt — IEEE 754 reciprocal square root, z = 1 / sqrt(a)

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_invsqrt.v` plus `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fp_divq`, `cip_fp_isqrt`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_invsqrt_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = 1 / sqrt(a) on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits, correctly rounded in every `rnd` mode, with
an 8-bit `status`. Special values follow IEEE 754-2019 rSqrt.
chisel-chipware lists no `CW_fp_invsqrt`, so there is no ChipWare wrapper.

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
| `z` | output | `sig_width+exp_width+1` | 1 / sqrt(a) |
| `status` | output | 8 | status flags |

## Behaviour

- Correctly rounded in every rnd mode; there is no `faithful_round`
  parameter (library-defined).
- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact,
  6 = 0, 7 divide by zero (a = ±0). Semantics library-defined.
- 1/sqrt(±0) = +inf with infinity and status[7]; -0 also gives +inf since
  there is no other operand.
- 1/sqrt(+inf) = +0 with the zero flag.
- Any other negative input, including -inf, gives the canonical quiet NaN
  with invalid. NaN input gives the canonical qNaN (invalid for an sNaN).
  A quiet NaN input does not set invalid: logic written around a block
  that flags every NaN input (treating all NaNs as signaling) needs
  checking against this choice.
- Tiny and huge cannot occur at the tested formats.
- `ieee_compliance = 0` behaves like 1 (library-defined).

## Implementation

- Normalize a = m · 2^k (m in [1, 2)). T = floor(2^(2P+3)/m) by SRT
  division (`cip_fp_divq`, carry-save remainder), halved when k is even.
- root = isqrt(T) (`cip_fp_isqrt`), i.e. floor(2^(P+1) · sqrt(2^j/m)) with
  j = 1 (k odd) or 0 (k even).
- The division and root remainders together form an exact sticky bit; root
  has P+1 or P+2 bits, so no rounding boundary lies between root and
  root + 1. Rounded once in `cip_fp_rnd`.
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.invsqrt`
  (`tests/fp/fpref.py`). Exhaustive (every input × 8 rnd) at (2, 3), (3, 4),
  fp16 and bfloat16; 60,000 directed + random vectors at fp32.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 329 / 1994.4 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 584 / 3632.2 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2548 / 16087.9 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1567 / 10082.2 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 10130 / 64914.8 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - fp16, `DW_fp_invsqrt.v`: division remainder dropped from the sticky bit
    (caught, exhaustive).
  - (3, 4), `DW_fp_invsqrt.v`: odd/even exponent compensation swapped
    (caught).
  - Shared `cip_fp_rnd.v` bugs (RNE ties, tininess before rounding, rnd = 4),
    run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_invsqrt #(.sig_width(23), .exp_width(8), .ieee_compliance(0)) u0 (
  .a(a), .rnd(rnd), .z(z), .status(status));
```
