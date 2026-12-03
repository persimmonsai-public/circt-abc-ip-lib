# DW_fp_sincos — IEEE 754 sine / cosine, faithfully rounded

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_sincos.v` plus `cip_fp_dec`, `cip_fp_norm`, `cip_fp_lzc`, `cip_fx_invpi`, `cip_fx_sctab`, `cip_fp_rnd`, `cip_fp_rsh` |
| ChipWare | [CW_fp_sincos](CW_fp_sincos.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sincos_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Computes the sine (`sin_cos` = 0) or cosine (`sin_cos` = 1) of an IEEE 754
binary floating-point word of `sig_width+exp_width+1` bits, with an 8-bit
`status`. With `pi_multiple` = 1 (default) the argument is in half turns:
z = sin/cos(π·a); with `pi_multiple` = 0 it is in radians: z = sin/cos(a).
There is no `rnd` input; z is faithfully rounded (library-defined
accuracy contract).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits; must be ≤ 58 |
| `exp_width` | 8 | exponent bits; ≤ 11 when `pi_multiple` = 0 |
| `ieee_compliance` | 0 | accepted and ignored |
| `pi_multiple` | 1 | 1: argument is π·a; 0: argument is a (radians) |
| `arch` | 0 | accepted and ignored |
| `err_range` | 1 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | argument |
| `sin_cos` | input | 1 | 0 = sine, 1 = cosine (the ChipWare table's encoding) |
| `z` | output | `sig_width+exp_width+1` | sin or cos |
| `status` | output | 8 | status flags |

## Behaviour

- Accuracy contract (library-defined): z is one of the two floating-point
  neighbours of the exact result, and exactly it when representable:
  `pi_multiple` = 1 when 2a is an integer (result 0 or ±1);
  `pi_multiple` = 0 only for a = ±0.
- Exact zeros: sin(πn) and sin(±0) take the sign of a (sine is odd);
  cos(π(n+½)) = +0. cos(±0) = 1.
- NaN gives the canonical quiet NaN (invalid only for an sNaN); ±inf gives
  the canonical qNaN with invalid.
- `status` (layout as for the family): inexact = result not exact; tiny =
  z subnormal (sine of a tiny a); zero = z is ±0; huge and infinity never.
- The internal value is rounded to nearest-even with a sticky 1.
- `ieee_compliance`, `arch` and `err_range` are accepted and ignored.
- Limits: sig_width ≤ 58 (96-entry CORDIC table); for radians exp_width ≤ 11
  (1280 bits of 1/π), and the guard-bit bound covers only fp(2,3), fp(3,4),
  fp16, bfloat16, fp32 and fp64. Other radian formats are not covered by
  that bound.

## Implementation

- Reduction to r = |a|/π mod 2 half turns. `pi_multiple` = 1: |a| mod 2,
  exact with T + sig_width + 1 fraction bits, T = ⌈(P+5)/2⌉.
  `pi_multiple` = 0: Payne–Hanek reduction, mantissa times a window of
  L = 3P + 21 bits of 1/π (`cip_fx_invpi`), r kept to 2P + 18 fraction bits.
- Fold to w in [0, ½] so z = ±sin(πw). Small w (< 2^-T): πw from a
  (P+4)×(P+7)-bit product; a tiny sine argument uses a directly (π·a, or a
  itself in radians below 2^-⌈(P+5)/2⌉).
- Otherwise a quarter-turn CORDIC as in `DW_sincos`, N = T + P + 4 steps
  (constants from `cip_fx_sctab`); absolute error below 2^-(T+P+2).
- Round once in `cip_fp_rnd` (rnd = 0, sticky 1). Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`): `fpref.sincos_pi_check`
  (exact reduction with `Fraction`, Taylor series in 125-digit `decimal`)
  for `pi_multiple` = 1, `fpref.sincos_rad_check` (610-digit π) for
  `pi_multiple` = 0 (`tests/fp/fpref.py`). The `fps` input kind targets
  inputs a few ulps from k/2, tiny inputs, and for radians the hardest
  input of every exponent (`fp.hard_radians`).
- Before regression, the hook was run by hand on every input and both
  `sin_cos` values: `pi_multiple` = 1 at fp(2,3), fp(3,4), fp16;
  `pi_multiple` = 0 at fp(2,3), fp(3,4), bfloat16. Zero mismatches. fp32
  has not been simulated.
- The hook's generic rule makes every configuration except fp32 exhaustive
  (every `a` × both `sin_cos` values; at most 2.2 M vectors); fp32 gets
  60,000 directed + random vectors.
- Manifest configurations (all with ieee_compliance=1, arch=0,
  err_range=1; manifest `vectors: 3000` is the gate-level simulation
  count), regressed 2026-10-28:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, pi_multiple=1 | PROVEN | PASS / PASS | 4816 / 31998.2 um² |
| sig_width=3, exp_width=4, pi_multiple=1 | PROVEN | PASS / PASS | 6742 / 44302.5 um² |
| sig_width=10, exp_width=5, pi_multiple=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 19885 / 130848.0 um² |
| sig_width=7, exp_width=8, pi_multiple=1 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 13846 / 91980.7 um² |
| sig_width=23, exp_width=8, pi_multiple=1 | SIM_PASS | SIM_PASS (Verilator rerun) / SIM_PASS (Verilator rerun) | 65297 / 422821.8 um² |
| sig_width=2, exp_width=3, pi_multiple=0 | PROVEN | PASS / PASS | 5692 / 37897.6 um² |
| sig_width=3, exp_width=4, pi_multiple=0 | PROVEN | PASS / PASS | 7833 / 52098.7 um² |
| sig_width=10, exp_width=5, pi_multiple=0 | PROVEN | SIM_PASS (Verilator rerun) / SKIPPED/SIM_PASS | 22765 / 153378.4 um² |
| sig_width=7, exp_width=8, pi_multiple=0 | PROVEN | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 17132 / 118254.7 um² |
| sig_width=23, exp_width=8, pi_multiple=0 | SIM_PASS | SIM_PASS (Verilator rerun) / SIM_PASS (Verilator rerun) | 76940 / 504866.7 um² |

- Planted bugs (`tests/controls.d/fp.yaml`), all in `DW_fp_sincos.v`; not
  yet run (not in `results/controls.md`):
  - fp16, `pi_multiple` = 1: T = (P + 6) / 4, πw used far beyond its range
    (the cubic term exceeds an ulp).
  - (3, 4), `pi_multiple` = 1: sine sign ignores which side of the nearest
    integer r lies.
  - fp16, `pi_multiple` = 0: radian reduction without the guard bits
    (FRX = P + 8).
  - Shared `cip_fp_rnd.v` bugs run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_sincos #(.sig_width(23), .exp_width(8), .ieee_compliance(0),
               .pi_multiple(1), .arch(0), .err_range(1)) u0 (
  .a(a), .sin_cos(sin_cos), .z(z), .status(status));
```
