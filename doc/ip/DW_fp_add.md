# DW_fp_add — IEEE 754 floating-point adder

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_add.v`, `rtl/dw/cip_fp_add.v`, `rtl/dw/cip_fp_dec.v`, `rtl/dw/cip_fp_rsh.v`, `rtl/dw/cip_fp_lzc.v`, `rtl/dw/cip_fp_rnd.v` |
| ChipWare | [CW_fp_add](CW_fp_add.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_add_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a + b for IEEE 754 binary floating-point operands of any `sig_width`/`exp_width`, rounded once by `rnd`. Operands and result are `sig_width+exp_width+1`-bit words (sign, biased exponent, fraction). The 8-bit `status` reports zero, infinity, invalid, tiny, huge and inexact.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `ieee_compliance` | 0 | Accepted; 0 behaves like 1 (full IEEE 754, library-defined). |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `b` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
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
- Exact zero sums are +0, or -0 when rnd = 3; adding zeros of one sign keeps that sign (-0 + -0 = -0). Library-defined, matches IEEE.
- inf - inf gives the canonical NaN with invalid.
- status[6] (huge_int) and status[7] are 0.
- ChipWare `CW_fp_add` parameters `arch` and `ieee_NaN_compliance` have no DW counterpart and are accepted and ignored by the wrapper.

## Implementation

- Thin wrapper around the shared add/sub core `cip_fp_add` with `sub` tied to 0.
- `cip_fp_add`: swap so |x| >= |y|, align y with guard/round bits and a jammed sticky bit (`cip_fp_rsh`), add or subtract, normalize by leading-zero count (`cip_fp_lzc`), round (`cip_fp_rnd`).
- Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`). Each configuration is simulated in Icarus against the exact reference `tests/fp/fpref.py` (`fpref.add`, written from IEEE 754 with `fractions.Fraction`); every bit of z and status is compared. Every spec job first reruns a 7,000-case cross-check of fpref against numpy (`tests/fp/crosscheck.py`).
- Exhaustive (reported PROVEN) at (2, 3) (32,768 vectors) and (3, 4) (524,288 vectors): every operand pair × every rnd code. fp16, bfloat16 and fp32: 60,000 directed + random vectors (reported SIM_PASS).
- One `ieee_compliance: 0` configuration ((3, 4)) is checked against the same IEEE reference.
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp32). Gate-level simulation uses 20,000 vectors (manifest `vectors`).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 285 / 1729.2 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 337 / 2180.8 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | PASS / PASS | 669 / 4269.1 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | PASS / PASS | 598 / 3716.1 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1439 / 8851.0 um² |
| sig_width=3, exp_width=4, ieee_compliance=0 | PROVEN | PASS / PASS | 337 / 2180.8 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `cip_fp_rnd.v`: RNE ties round down instead of to even — run on this block at (2, 3).
- `cip_fp_rnd.v`: rnd = 4 (ties away) behaves like nearest-even — run on this block at fp16 (10, 5), caught by random vectors.
- `cip_fp_rnd.v`: tininess detected before rounding — run on `DW_fp_mult` (2, 3); shared rounder used by this block.
- `cip_fp_add.v`: exact-zero difference is +0 even when rounding toward -inf — run on `DW_fp_sub` (3, 4); shared add/sub core used by this block.

## Example

```verilog
DW_fp_add #(.sig_width(23), .exp_width(8), .ieee_compliance(1)) u0 (
  .a(a), .b(b), .rnd(rnd), .z(z), .status(status));
```
