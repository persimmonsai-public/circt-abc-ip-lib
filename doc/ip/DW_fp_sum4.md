# DW_fp_sum4 — IEEE 754 fused four-operand adder, z = a + b + c + d

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_sum4.v` plus `cip_fp_dec`, `cip_fp_fxr`, `cip_fp_lzc`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sum4_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a + b + c + d on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits. The operation is fused: the exact sum is
rounded once, by `rnd`. An 8-bit `status` describes the result.
chisel-chipware lists no `CW_fp_sum4`, so there is no ChipWare wrapper.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | accepted; 0 behaves like 1 (library-defined) |
| `arch_type` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | operand |
| `b` | input | `sig_width+exp_width+1` | operand |
| `c` | input | `sig_width+exp_width+1` | operand |
| `d` | input | `sig_width+exp_width+1` | operand |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | a + b + c + d |
| `status` | output | 8 | status flags |

## Behaviour

- Fused single rounding (library-defined).
- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny (after rounding),
  4 huge, 5 inexact; bits 6 and 7 are 0. Semantics library-defined.
- Exact zero sums: when all four operands have the same sign (so all are
  zeros of that sign), z keeps that sign, also when rnd = 3. Every other
  exact zero sum is +0, or -0 when rnd = 3.
- +inf and -inf operands together give NaN with invalid. NaN results are
  the canonical quiet NaN; sNaN operands raise invalid.
- Overflow gives ±inf or ±MaxNorm by mode, as for the whole family.
- `ieee_compliance = 0` behaves like 1; `arch_type` is accepted and ignored
  (library-defined).

## Implementation

- Exact fixed-point accumulation over the whole finite range: each
  significand is shifted left by (biased exponent - 1) into a
  TW = P + 2^exp_width - 3 bit field whose LSB is the smallest subnormal,
  so every finite operand is held exactly.
- The four signed terms are added exactly (two extra carry bits); the
  magnitude is normalized, cut to P+2 bits plus a jammed sticky bit and
  rounded once by `cip_fp_fxr`. No term is truncated, so any cancellation
  leaves the exact remainder.
- The field grows with the exponent range: 277 bits for fp32 (family page).
  Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.sum4`
  (`tests/fp/fpref.py`). Directed + random at all five formats (never
  exhaustive, 60,000 vectors): half are drawn from the directed
  special-value cross product, and a sixth of all vectors are replaced by
  structured cancellations (`cancel_vectors`). One-off
  `CIP_FP_VECTORS=1500000` runs at (2, 3) and (3, 4) also passed.
- SAT netlist equivalence does not finish (300 s) on the full-range
  accumulator, except (2, 3) on Nangate45; the rest fall back to gate-level
  simulation (TIMEOUT/SIM_PASS).
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | SIM_PASS | TIMEOUT/SIM_PASS / PASS | 577 / 3747.3 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 916 / 6321.1 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2219 / 15023.2 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 14151 / 85615.9 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 16041 / 97189.5 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - (3, 4), `DW_fp_sum4.v`: exact-zero sum sign ignores the fourth operand
    (caught).
  - fp16, `cip_fp_fxr.v`: accumulator bits below the round bit not jammed
    into sticky (caught).
  - Shared `cip_fp_rnd.v` bugs (RNE ties, tininess before rounding, rnd = 4),
    run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_sum4 #(.sig_width(23), .exp_width(8), .ieee_compliance(0), .arch_type(0)) u0 (
  .a(a), .b(b), .c(c), .d(d), .rnd(rnd), .z(z), .status(status));
```
