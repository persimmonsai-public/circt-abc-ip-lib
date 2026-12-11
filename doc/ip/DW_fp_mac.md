# DW_fp_mac — IEEE 754 fused multiply-add, z = a * b + c

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_mac.v` plus `cip_fp_dec`, `cip_fp_norm`, `cip_fp_rsh`, `cip_fp_lzc`, `cip_fp_rnd` |
| ChipWare | [CW_fp_mac](CW_fp_mac.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_mac_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = (a * b) + c on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits. The operation is fused: the exact a·b + c is
rounded once, by `rnd`. An 8-bit `status` describes the result.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | accepted; 0 behaves like 1 (library-defined) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | multiplicand |
| `b` | input | `sig_width+exp_width+1` | multiplier |
| `c` | input | `sig_width+exp_width+1` | addend |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | a * b + c |
| `status` | output | 8 | status flags |

## Behaviour

- Fused single rounding (library-defined).
- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny (after rounding),
  4 huge, 5 inexact; bits 6 and 7 are 0. Semantics library-defined.
- 0 * inf raises invalid even when c is a quiet NaN (IEEE leaves this to
  the implementation; library-defined). An infinite product plus an
  opposite-signed infinite c gives NaN with invalid.
- NaN results are the canonical quiet NaN; sNaN operands raise invalid.
- Exact zero results: when the product and c are both zero with the same
  sign, z is that zero ((-0) + (-0) = -0, and (+0) + (+0) = +0 even when
  rnd = 3). Every other exact zero is +0, or -0 when rnd = 3.
- Overflow gives ±inf or ±MaxNorm by mode, as for the whole family.
- `ieee_compliance = 0` behaves like 1 (library-defined).

## Implementation

- Form the exact P x P product of the significands as they are (a subnormal
  a or b is not normalized first; the product's leading zeros are removed by
  the final normalization), align c against it in a 3P+5-bit window, with the
  alignment shift taken from one three-operand sum of the exponent fields;
  bits of c below the window, or a product far below c, become a jammed
  sticky bit (exact also for an unnormalized product: see the RTL header).
- Add/subtract, normalize (`cip_fp_lzc`), round once in `cip_fp_rnd`.
- Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.mac`
  (`tests/fp/fpref.py`). Exhaustive at (2, 3) (2,097,152 vectors); 60,000
  directed + random vectors elsewhere. A one-off `CIP_FP_VECTORS=1500000`
  run at (3, 4) also passed.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 811 / 4997.3 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | SIM_PASS | PASS / PASS | 1011 / 6336.1 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2580 / 16550.9 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1958 / 12176.7 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 7258 / 49277.3 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - (2, 3), `DW_fp_mac.v`: addend bits shifted out of the window not jammed
    into sticky (caught).
  - Shared `cip_fp_rnd.v` bugs (RNE ties, tininess before rounding, rnd = 4),
    run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_mac #(.sig_width(23), .exp_width(8), .ieee_compliance(0)) u0 (
  .a(a), .b(b), .c(c), .rnd(rnd), .z(z), .status(status));
```
