# DW_fp_dp4 — fused IEEE 754 4-term dot product

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_dp4.v`, `rtl/dw/cip_fp_dec.v`, `rtl/dw/cip_fp_fxr.v`, `rtl/dw/cip_fp_lzc.v`, `rtl/dw/cip_fp_rnd.v`, `rtl/dw/cip_fp_rsh.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_dp4_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = (a * b) + (c * d) + (e * f) + (g * h) for IEEE 754 operands. The exact sum of the 4 exact products is rounded once by `rnd`. chisel-chipware lists no `CW_fp_dp4`, so there is no ChipWare wrapper.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `ieee_compliance` | 0 | Accepted; 0 behaves like 1 (full IEEE 754, library-defined). |
| `arch_type` | 0 | Accepted and ignored. |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `b` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `c` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `d` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `e` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `f` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `g` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `h` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `rnd` | input | 3 | Rounding mode (encoding under Behaviour). |
| `z` | output | `sig_width+exp_width+1` | Result. |
| `status` | output | 8 | Status flags (layout under Behaviour). |

## Behaviour

- rnd encoding (library-defined, may differ from the vendor's; doc/families/fp.md): 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0.
- status[7:0] (library-defined bit positions and semantics, may differ from the vendor's): bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact, 6 huge_int, 7 block-specific.
- Tininess is detected after rounding (tiny = nonzero result whose rounding with an unbounded exponent is below MinNorm, exact or not). Subnormals are produced by gradual underflow.
- Every NaN result is the canonical quiet NaN (sign 0, exponent all ones, fraction `10...0`); no payload is propagated. A quiet NaN operand does not raise invalid; a signaling NaN (fraction MSB 0) does.
- Results that are NaN, inf or zero because an operand was special get only the flag describing z (infinity or zero) and invalid, never tiny, huge or inexact.
- Overflow gives ±inf or ±MaxNorm by mode: RTZ gives MaxNorm, RUP gives MaxNorm for negative results, RDN for positive results, all other modes inf.
- ieee_compliance = 0 behaves like 1 (library-defined): full IEEE 754 with subnormals, NaNs, infinities and signed zeros.
- Fused: the exact result is rounded once. 0 * inf raises invalid even when another operand is a quiet NaN (library-defined; IEEE leaves this to the implementation).
- +inf and -inf products together give the canonical NaN with invalid.
- Exact zero result (library-defined): the products' common sign when they all agree (-0 when every product is -0), else +0, or -0 when rnd = 3.
- Otherwise an infinite product gives ±inf with its sign.
- status[6] and status[7] are 0.

## Implementation

- Exact fixed-point accumulation over the whole product range (not the window-and-jam alignment of dp2): each exact P × P significand product is shifted left by (ex − 1) + (ey − 1) into a TW = 2P + 2·(2^exp_width − 3) bit field whose LSB is the square of the smallest subnormal, plus two carry bits and a sign.
- The signed products are added exactly; `cip_fp_fxr` normalizes the magnitude, cuts it to P+2 bits plus a jammed sticky bit and rounds once (`cip_fp_rnd`).
- Correct by construction, but the field grows with the exponent range: 556 bits for fp32 (family page). Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`). Each configuration is simulated in Icarus against the exact reference `tests/fp/fpref.py` (`fpref.dp4`, written from IEEE 754 with `fractions.Fraction`); every bit of z and status is compared. Every spec job first reruns a 7,000-case cross-check of fpref against numpy (`tests/fp/crosscheck.py`).
- Directed + random (reported SIM_PASS) at all five formats: 60,000 vectors each; the special-value cross product is sampled rather than enumerated. A sixth of the vectors are structured exact and near cancellations (`cancel_vectors` in the hook), plus inf − inf and 0 · inf next to finite terms. One-off `CIP_FP_VECTORS=1500000` runs at (2, 3) and (3, 4) passed.
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp16, bfloat16, fp32). Gate-level simulation uses 3,000 vectors (manifest `vectors`). SAT does not finish (300 s) on the full-range accumulator even at (2, 3) / (3, 4); those fall back to gate-level simulation (TIMEOUT/SIM_PASS).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 1169 / 7996.4 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 2246 / 14995.6 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 7040 / 47700.7 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 31538 / 189152.7 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 45855 / 283284.2 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_dp4.v`: 0 * inf in the fourth product not detected when the zero is g — run on this block at (2, 3).
- `DW_fp_dp4.v`: accumulator one carry bit short for four products — run on this block at fp16 (10, 5); caught by 1 of 60,000 vectors (a sum of four near-MaxNorm products).
- `cip_fp_fxr.v`: accumulator bits below the round bit not jammed into sticky — run on `DW_fp_sum4` fp16 (10, 5); shared fixed-point rounder used by this block.
- `cip_fp_rnd.v`: RNE ties round down instead of to even — run on `DW_fp_add` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: tininess detected before rounding — run on `DW_fp_mult` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: rnd = 4 (ties away) behaves like nearest-even — run on `DW_fp_add` fp16 (10, 5), caught by random vectors; shared rounder used by this block.

## Example

```verilog
DW_fp_dp4 #(.sig_width(23), .exp_width(8), .ieee_compliance(1), .arch_type(0)) u0 (
  .a(a), .b(b), .c(c), .d(d), .e(e), .f(f), .g(g), .h(h),
  .rnd(rnd), .z(z), .status(status));
```
