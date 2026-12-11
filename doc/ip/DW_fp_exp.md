# DW_fp_exp — IEEE 754 natural exponential, faithfully rounded

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_exp.v`, `rtl/dw/cip_fp_dec.v`, `rtl/dw/cip_fp_fix.v`, `rtl/dw/cip_fp_rsh.v`, `rtl/dw/cip_fp_exp2c.v`, `rtl/dw/cip_fp_rnd.v` |
| ChipWare | [CW_fp_exp](CW_fp_exp.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_exp_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = e^a for an IEEE 754 operand. There is no rounding-mode input: the result is faithfully rounded (library-defined accuracy contract). The 8-bit `status` reports zero, infinity, invalid, tiny, huge and inexact.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `ieee_compliance` | 0 | Accepted and ignored (full IEEE behaviour). |
| `arch` | 0 | Accepted and ignored. |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `z` | output | `sig_width+exp_width+1` | Result. |
| `status` | output | 8 | Status flags (layout under Behaviour). |

## Behaviour

- Accuracy contract (library-defined): z is faithfully rounded — one of the two floating-point neighbours of the exact result, within 1 ulp; exactly the result when it is representable.
- Exact results: only e^0 = 1 (every other e^a is irrational), so for finite a, inexact = a != 0 (e^-inf = +0 is exact).
- There is no `rnd` input; the internal approximation is rounded to nearest-even.
- status (library-defined): inexact = exact result not representable; huge = z is +inf from a finite a (an overflowing result may come out as MaxNorm or +inf under the faithful contract; huge is set only with +inf); tiny = z subnormal, or 0 from a nonzero result (may also be set when z = MinNorm); zero and infinity describe z; invalid = signaling NaN input; bits 6-7 are 0.
- Specials: f(NaN) = canonical qNaN, f(+inf) = +inf, f(-inf) = +0 (exact), f(±0) = 1 (exact).
- `arch` and `ieee_compliance` are accepted and ignored (full IEEE behaviour).
- Limit: sig_width ≤ 64 (the constant table holds 72 entries of 128 bits).
- `CW_fp_exp`'s `arch` is accepted and ignored by the wrapper.

## Implementation

- |a| becomes fixed point (`cip_fp_fix`) and is multiplied by a truncated log2(e) constant: t = |a|·log2(e) with Q = sig_width + 8 + clog2(sig_width + 5) fraction bits (error < 2^-(Q+1)).
- 2^frac(x) by additive normalization (`cip_fp_exp2c`): sig_width + 4 shift-and-add steps with constants log2(1 + 2^-i); internal error below 1/8 ulp (sampling the whole fraction grid in Python gave at most 0.127 half-ulp). For binary32, a 128-entry table and a quadratic summed as one expression instead (`tests/fp/gen_exp2q.py`; operands truncated to the widths the error needs, error below 2^-27.9 = 1/16 ulp, faithful on all 2^32 inputs).
- Rounded to nearest-even by `cip_fp_rnd` with a sticky bit set whenever the exact result is irrational.
- Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`), checking the faithful-rounding contract against a 120-digit `decimal` reference (`fpref.exp_check` in `tests/fp/fpref.py`), not against one exact answer.
- Exhaustive (every input, reported PROVEN) at (2, 3), (3, 4), fp16 and bfloat16. fp32: directed + random (reported SIM_PASS), half the random inputs drawn from |a| < 2^(exp_width+1).
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp16, bfloat16, fp32). Gate-level simulation uses 3,000 vectors (manifest `vectors`).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 1264 / 8535.7 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 1619 / 11140.7 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 3899 / 26127.6 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 3346 / 22978.3 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 10807 / 72663.4 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_exp.v`: inexact lost when the approximation happens to round exactly (sticky tied to 0) — run on this block at bfloat16 (7, 8).
- `cip_fp_exp2c.v`: too few shift-and-add steps (N = sig_width + 1 instead of sig_width + 4), error exceeds the faithful-rounding budget — run on `DW_fp_exp2` fp16 (10, 5); shared 2^x core used by this block.
- `cip_fp_rnd.v`: RNE ties round down instead of to even — run on `DW_fp_add` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: tininess detected before rounding — run on `DW_fp_mult` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: rnd = 4 (ties away) behaves like nearest-even — run on `DW_fp_add` fp16 (10, 5), caught by random vectors; shared rounder used by this block.

## Example

```verilog
DW_fp_exp #(.sig_width(23), .exp_width(8), .ieee_compliance(1), .arch(0)) u0 (
  .a(a), .z(z), .status(status));
```
