# DW_fp_square — IEEE 754 floating-point square, z = a * a

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_square.v` plus `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_square_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a * a on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits, correctly rounded by `rnd`, with an 8-bit
`status`. Every non-NaN result is positive. chisel-chipware lists no
`CW_fp_square`, so there is no ChipWare wrapper.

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
| `z` | output | `sig_width+exp_width+1` | a * a |
| `status` | output | 8 | status flags |

## Behaviour

- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny (after rounding),
  4 huge, 5 inexact; bits 6 and 7 are 0. Semantics library-defined.
- Every non-NaN result is positive: (-0)^2 = +0, (-inf)^2 = +inf
  (library-defined); otherwise as `DW_fp_mult` with b = a.
- NaN input gives the canonical quiet NaN; invalid is raised only for an
  sNaN. ±inf gives +inf with the infinity flag only.
- Overflow gives +inf or +MaxNorm by mode, as for the whole family.
- `ieee_compliance = 0` behaves like 1 (library-defined).

## Implementation

- One decoder and normalizer, P x P square (P = sig_width + 1), one-bit
  normalize, round in `cip_fp_rnd`.
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.square`
  (`tests/fp/fpref.py`). Exhaustive (every input × 8 rnd) at (2, 3), (3, 4),
  fp16 and bfloat16 (512, 2,048, 524,288, 524,288 vectors); 60,000 directed
  + random vectors at fp32.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 157 / 922.1 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 211 / 1253.7 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 775 / 4943.5 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 501 / 3144.3 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2971 / 20830.0 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - `DW_fp_square` fp16, `DW_fp_square.v`: spurious sticky bit when the
    square needs a normalizing shift (caught, exhaustive).
  - Shared `cip_fp_rnd.v` bugs (RNE ties, tininess before rounding, rnd = 4),
    run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_square #(.sig_width(23), .exp_width(8), .ieee_compliance(0)) u0 (
  .a(a), .rnd(rnd), .z(z), .status(status));
```
