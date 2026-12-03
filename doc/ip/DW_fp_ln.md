# DW_fp_ln — IEEE 754 natural logarithm, z = ln(a), faithfully rounded

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_ln.v` plus `cip_fp_log`, `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fx_ctab`, `cip_fx_l2e`, `cip_fp_fxr`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | [CW_fp_ln](CW_fp_ln.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_ln_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Computes z = ln(a) on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits, with an 8-bit `status`. There is no `rnd`
input. The result is faithfully rounded (library-defined accuracy
contract) and exact where ln(a) is representable, which is only a = 1.
The datapath is shared with `DW_fp_log2` in `cip_fp_log` (KIND = 1).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 10 | fraction bits; must be ≤ 56 |
| `exp_width` | 5 | exponent bits |
| `ieee_compliance` | 0 | accepted and ignored (full IEEE behaviour) |
| `extra_prec` | 0 | accepted and ignored (always the most accurate result) |
| `arch` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | operand |
| `z` | output | `sig_width+exp_width+1` | ln(a) |
| `status` | output | 8 | status flags |

## Behaviour

- Accuracy contract (library-defined): z is one of the two floating-point
  neighbours of the exact result, and exactly the result where it is
  representable (ln(1) = 0). Rounding is to nearest-even from the internal
  value.
- `status` (layout as for the family): inexact = the exact result is not
  representable; tiny = z subnormal (small formats only, results near 1);
  zero = z is ±0 (only ln(1)); huge never.
- ln(±0) = -inf with infinity and status[7] (divide by zero).
- ln(+inf) = +inf with infinity.
- NaN gives the canonical quiet NaN (invalid only for an sNaN); a < 0,
  including -inf, gives the canonical qNaN with invalid.
- `ieee_compliance`, `extra_prec` and `arch` are accepted and ignored.
- Limit: sig_width ≤ 56 (64-entry constant table, Q ≤ 126).

## Implementation

- a = u · 2^E', u in [1, 2) with subnormals normalized; ln(a) = E' · ln 2 +
  ln(u).
- ln(u) in fixed point with Q = 2P + 5 + clog2(N0 + 1) fraction bits:
  N0 = P + 7 steps of multiplicative normalization (constants
  log(1 + 2^-i) and ln 2 from `cip_fx_ctab`), then the residual
  d = (2 − x)/2 taken to first order with k = 1. Absolute error below
  2^-(2P+2).
- E' · ln 2 + ln(u) is formed exactly in fixed point; a sticky 1 is
  appended unless the result is exact, and `cip_fp_fxr` rounds once.
- `cip_fx_l2e` is instantiated inside `cip_fp_log` but only used for
  KIND = 0. Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) checks the faithful-rounding
  contract with `fpref.log_check(..., base2=False)` (`tests/fp/fpref.py`,
  120-digit `decimal`). The `fpl` input kind puts half the random vectors
  within a few ulps of 1 or of a power of two.
- Before regression, a bit-accurate Python model of the datapath met the
  contract on every input of fp(2,3), fp(3,4), fp16 and bfloat16 and on
  3,400 fp32 inputs near 1 (family page).
- The hook's generic rule makes every configuration except fp32 exhaustive
  (every input; the input space is at most 2.2 M vectors); fp32 gets
  60,000 directed + random vectors.
- Manifest configurations (manifest `vectors: 3000` is the gate-level
  simulation count), regressed 2026-10-28:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1, extra_prec=0, arch=0 | PROVEN | PASS / PASS | 1840 / 13265.2 um² |
| sig_width=3, exp_width=4, ieee_compliance=1, extra_prec=0, arch=0 | PROVEN | PASS / PASS | 2634 / 17543.1 um² |
| sig_width=10, exp_width=5, ieee_compliance=1, extra_prec=0, arch=0 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 8206 / 53219.8 um² |
| sig_width=7, exp_width=8, ieee_compliance=1, extra_prec=0, arch=0 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 6036 / 38479.4 um² |
| sig_width=23, exp_width=8, ieee_compliance=1, extra_prec=0, arch=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 26093 / 164963.2 um² |

- Planted bugs (`tests/controls.d/fp.yaml`): none name `DW_fp_ln`. The two
  `cip_fp_log.v` bugs (ten normalization steps short; u = 1 not forced to
  log(u) = 0) are listed for `DW_fp_log2` (not yet run) but sit in the shared file. The
  `cip_fp_fxr.v` sticky bug is run on `DW_fp_sum4`; shared `cip_fp_rnd.v`
  bugs on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_ln #(.sig_width(10), .exp_width(5), .ieee_compliance(0),
           .extra_prec(0), .arch(0)) u0 (
  .a(a), .z(z), .status(status));
```
