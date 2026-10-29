# DW_fp_sub — IEEE 754 floating-point subtractor, z = a - b

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_sub.v` plus `cip_fp_add`, `cip_fp_dec`, `cip_fp_rsh`, `cip_fp_lzc`, `cip_fp_rnd` |
| ChipWare | [CW_fp_sub](CW_fp_sub.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sub_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a - b on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits (sign, biased exponent, fraction), rounded by
`rnd`, and reports an 8-bit `status`. Subnormals, NaNs, infinities and
signed zeros are handled as in IEEE 754.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | accepted; 0 behaves like 1 (full IEEE, library-defined) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | minuend |
| `b` | input | `sig_width+exp_width+1` | subtrahend |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | a - b |
| `status` | output | 8 | status flags |

## Behaviour

- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact,
  6 and 7 are 0 for this block. Layout and semantics library-defined.
- Tininess is detected after rounding (library-defined).
- Every NaN result is the canonical quiet NaN (sign 0, fraction `10...0`);
  no payload propagation. A signaling NaN operand raises invalid, a quiet
  NaN does not. inf - inf of the same sign gives NaN with invalid.
- Overflow gives ±inf or ±MaxNorm by mode (RTZ MaxNorm; RUP MaxNorm for
  negative results; RDN MaxNorm for positive results; otherwise inf).
- An exact zero difference from effective subtraction (for example
  x - x) is +0, or -0 when rnd = 3. When a and -b are zeros of the same
  sign the result keeps that sign: (-0) - (+0) = -0, (+0) - (-0) = +0.
- Results that are special because an operand is special get only the
  zero/infinity flag and invalid, never tiny, huge or inexact.
- `ieee_compliance = 0` behaves like 1 (library-defined).

## Implementation

- A thin wrapper around the shared add/sub core `cip_fp_add` with `sub`
  tied to 1.
- `cip_fp_add` decodes both operands, aligns the smaller one with a
  sticky right shift (`cip_fp_rsh`), adds/subtracts, normalizes
  (`cip_fp_lzc`) and rounds once in the shared rounder `cip_fp_rnd`.
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`): Icarus simulation against the
  exact reference `tests/fp/fpref.py` (`add(..., sub=1)`), every bit of `z`
  and `status` compared. Exhaustive at (2, 3) and (3, 4) (reported PROVEN),
  60,000 directed + random vectors otherwise (SIM_PASS).
- Manifest configurations (numbers from the 2026-10-27 run, local
  `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 289 / 1696.6 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 337 / 2180.8 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | PASS / PASS | 669 / 4269.1 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | PASS / PASS | 598 / 3716.1 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1439 / 8851.0 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - `DW_fp_sub` (3, 4), `cip_fp_add.v`: exact-zero difference is +0 even
    when rounding toward -inf (caught).
  - Shared rounder `cip_fp_rnd.v`, exercised on `DW_fp_add` / `DW_fp_mult`:
    RNE ties round down; tininess detected before rounding; rnd = 4 behaves
    like nearest-even.

## Example

```verilog
DW_fp_sub #(.sig_width(23), .exp_width(8), .ieee_compliance(0)) u0 (
  .a(a), .b(b), .rnd(rnd), .z(z), .status(status));
```
