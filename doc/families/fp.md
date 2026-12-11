# Floating point (`DW_fp_*`, `CW_fp_*`)

IEEE 754-2019 binary floating point at any `sig_width` (fraction bits) and
`exp_width` (exponent bits). Every block takes and returns
`sig_width+exp_width+1`-bit words: sign, biased exponent, fraction.

## Blocks

| block | function | interface source |
|---|---|---|
| `DW_fp_add` | z = a + b | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_add_inst.v |
| `DW_fp_sub` | z = a - b | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sub_inst.v |
| `DW_fp_addsub` | z = a + b (op = 0) or a - b (op = 1) | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_addsub_inst.v |
| `DW_fp_mult` | z = a * b | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_mult_inst.v |
| `DW_fp_div` | z = a / b | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_div_inst.v |
| `DW_fp_recip` | z = 1 / a | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_recip_inst.v |
| `DW_fp_sqrt` | z = sqrt(a) | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sqrt_inst.v |
| `DW_fp_mac` | z = a * b + c, fused | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_mac_inst.v |
| `DW_fp_dp2` | z = a * b + c * d, fused | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_dp2_inst.v |
| `DW_fp_sum3` | z = a + b + c, fused | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sum3_inst.v |
| `DW_fp_sum4` | z = a + b + c + d, fused | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sum4_inst.v |
| `DW_fp_dp3` | z = a * b + c * d + e * f, fused | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_dp3_inst.v |
| `DW_fp_dp4` | z = a * b + c * d + e * f + g * h, fused | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_dp4_inst.v |
| `DW_fp_square` | z = a * a | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_square_inst.v |
| `DW_fp_invsqrt` | z = 1 / sqrt(a), correctly rounded | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_invsqrt_inst.v |
| `DW_fp_div_seq` | z = a / b in num_cyc clock cycles (multi-cycle) | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_div_seq_inst.v |
| `DW_fp_exp2` | z = 2^a, faithfully rounded | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_exp2_inst.v |
| `DW_fp_exp` | z = e^a, faithfully rounded | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_exp_inst.v |
| `DW_fp_log2` | z = log2(a), faithfully rounded | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_log2_inst.v |
| `DW_fp_ln` | z = ln(a), faithfully rounded | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_ln_inst.v |
| `DW_fp_sincos` | z = sin/cos(πa) (pi_multiple = 1) or sin/cos(a), faithfully rounded | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sincos_inst.v |
| `DW_fp_cmp` | compare, plus min/max outputs | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_cmp_inst.v |
| `DW_fp_flt2i` | float to `isize`-bit two's complement integer | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_flt2i_inst.v |
| `DW_fp_i2flt` | `isize`-bit integer to float (`isign` = 1 signed, 0 unsigned) | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_i2flt_inst.v |

Parameter names, order and defaults come from the `_inst.v` templates, with
the `_inst.vhd` generic maps for the exact names. `DW_fp_flt2i` follows the
Verilog template, which has a fourth parameter `ieee_compliance` that the
VHDL template lacks. The `DW_fp_square` and `DW_fp_invsqrt` Verilog templates
name their parameters `sig_width`, `exp_width`, `ieee_compliance` directly;
the VHDL generic maps give the same names. `DW_fp_div_seq` has no `hold`
input (unlike the integer `DW_div_seq`), and a ninth parameter
`internal_reg`.

ChipWare wrappers are in `rtl/cw/CW_fp_*.v`, generated from
`rtl/cw/tables/fp.py`. Their interfaces come from the chisel-chipware
tables (`chipware/src/CW_fp_*.scala`). The wrappers are `CW_fp_add`,
`_sub`, `_addsub`, `_mult`, `_div`, `_sqrt`, `_recip`, `_mac`, `_cmp`,
`_flt2i`, `_i2flt`, `_exp`, `_exp2`, `_div_seq`, and (added since the
last run) `_ln`, `_log2` and `_sincos`. Their defaults are sig_width = 23, exp_width = 8
and ieee_compliance = 1 (`CW_fp_div_seq`: ieee_compliance = 0, num_cyc = 5;
`CW_fp_sincos`: sig_width = 33, exp_width = 6; as their tables give).
chisel-chipware lists no `CW_fp_sum3`, `_sum4`, `_dp2/3/4`, `_square` or
`_invsqrt` (checked 2026-12-03 at `d22243ff4`, its latest commit,
2023-10-19), so those have no ChipWare wrapper; a design that names
`CW_fp_invsqrt` uses `DW_fp_invsqrt`, which has the same ports. Some ChipWare parameters have no DW counterpart.
They are accepted and ignored: `arch` (add, mult, recip, exp, exp2),
`ieee_NaN_compliance` (add) and `quieten_nans` (cmp; NaNs always pass
through unchanged). `CW_fp_sqrt` lists a 2-bit `rnd`, which drives DW
`rnd[1:0]`, with `rnd[2]` = 0. `CW_fp_div_seq` lists a 1-bit `rnd`, which
drives DW `rnd[0]` (0 = nearest-even, 1 = toward zero), with `rnd[2:1]` = 0;
its `arch` is accepted and ignored. Its table describes input_mode /
output_mode as "0 = registered, 1 = non-registered", the opposite of
`CW_div_seq`'s table ("registered inputs/outputs", default 1); the wrapper
passes them straight through, so 1 = registered, as for every `_seq` block
here.

Internal helpers have no vendor name. They are `cip_fp_dec` (field
decode), `cip_fp_norm` (normalize a subnormal), `cip_fp_lzc` (leading
zeros), `cip_fp_rsh` (right shift with sticky), `cip_fp_rnd` (the shared
rounder: subnormals, overflow, flags), `cip_fp_add` (add/sub core),
`cip_fp_divq` (SRT significand divider, carry-save remainder, overlapped
digit selection on every OV-th row, OV = 1 all, 0 none, -n all but every
n-th; the digit vectors are outputs too), `cip_fp_isqrt` (integer square root
with remainder), `cip_fp_isqrt_n` (SRT square root of a normalized radicand,
overlapped digit selection as `cip_fp_divq`), `cip_fp_isqrt_sd` (the same
root of a radicand given as two words whose low bits may arrive late:
`DW_fp_invsqrt` feeds it the divider's digit vectors), `cip_fp_fix` (float to fixed point),
`cip_fp_exp2c` (2^x by shift-and-add) and `cip_fp_fxr` (normalize and round
an exact fixed-point magnitude; sum4, dp3, dp4). No Verilog functions are used.

## Encodings

Both encodings below are **library-defined**: this project's own choice.
The public interface material gives only the port widths (`rnd` 3 bits,
`status` 8 bits), not their meaning, so the vendor components may encode
either differently, and this library may change them. A design written
for the vendor components must check its `rnd` constants and `status`
bit uses against this table.

**rnd.** 3 bits.

| rnd | mode |
|---|---|
| 0 | round to nearest, ties to even |
| 1 | toward zero |
| 2 | toward +inf |
| 3 | toward -inf |
| 4 | round to nearest, ties away from zero ("up": a tie increments the magnitude) |
| 5 | away from zero |
| 6, 7 | reserved: behave like 0 |

**status[7:0].** Bit positions and semantics are this library's own.

| bit | name | set when |
|---|---|---|
| 0 | zero | z is ±0 (flt2i: the integer is 0) |
| 1 | infinity | z is ±inf (also an exact inf from an inf operand, and x/0) |
| 2 | invalid | IEEE invalid operation: a signaling NaN operand, inf - inf, 0 * inf, 0/0, inf/inf, sqrt(negative), flt2i NaN/overflow |
| 3 | tiny | nonzero exact result whose rounding with an unbounded exponent is below MinNorm (IEEE tininess *after* rounding). Set whether or not the result is exact |
| 4 | huge | overflow: the rounded result with an unbounded exponent exceeds MaxNorm |
| 5 | inexact | z differs from the exact result (overflow always counts) |
| 6 | huge_int | flt2i: the rounded value does not fit in `isize` bits, or a = ±inf |
| 7 | div, recip, div_seq: divide by zero (finite nonzero / ±0); invsqrt: a = ±0. cmp: "this output is operand a". Elsewhere 0 |

Results that are NaN, inf or zero because an operand was special (for
example inf + 1 or 0 * 5) get only the flag that describes z (infinity
or zero) and invalid, never tiny, huge or inexact.

## Library-defined behaviour

Everything here is pinned by the reference model (`tests/fp/fpref.py`) and
so by the spec check.

- **ieee_compliance.** Both 0 and 1 give full IEEE 754 behaviour:
  subnormal inputs and outputs (gradual underflow), NaNs, infinities and
  signed zeros. The public material does not define what ieee_compliance
  = 0 changes in `DW_fp_*`; shipping a guessed flush-to-zero scheme
  would be worse than a documented superset. One `ieee_compliance: 0`
  configuration each of add and mult is in the manifest and checked
  against the same IEEE reference.
- **NaN output.** Every NaN result is the canonical quiet NaN: sign 0,
  exponent all ones, fraction `10...0`. No payload is propagated. A quiet
  NaN operand does not raise invalid; a signaling NaN (fraction MSB 0) does.
- **Overflow** gives ±inf or ±MaxNorm by mode: RTZ gives MaxNorm, RUP
  gives MaxNorm for negative results, RDN gives MaxNorm for positive
  results, and all other modes give inf (IEEE 754-2019 7.4 for the IEEE
  rounding directions).
- **Exact zero sums** (add, sub, mac, dp2, dp3, dp4, sum3, sum4) are +0, or
  -0 when rnd = 3. Adding zeros of one sign keeps that sign: sum3/sum4 give
  -0 when every operand is -0, dp2/dp3/dp4 when every product is -0, as
  IEEE 754-2019 6.3 specifies.
- **Fused operations.** `DW_fp_mac`, `DW_fp_dp2`, `DW_fp_dp3`, `DW_fp_dp4`,
  `DW_fp_sum3` and `DW_fp_sum4` round the exact result once. 0 * inf
  raises invalid even when another operand is a quiet NaN, which IEEE
  leaves to the implementation. +inf and -inf terms together (products for
  dp3/dp4) give NaN with invalid.
- **square.** Every non-NaN result is positive ((-0)^2 = +0, (-inf)^2 =
  +inf); otherwise as `DW_fp_mult` with b = a.
- **invsqrt.** Correctly rounded in every rnd mode (no `faithful_round`
  parameter exists). Special values follow IEEE 754-2019 rSqrt:
  1/sqrt(±0) = +inf with infinity and status[7] (divide by zero; there is
  no other operand, so -0 also gives +inf), 1/sqrt(+inf) = +0, any other
  negative input including -inf gives NaN with invalid. Tiny and huge
  cannot occur at the tested formats.
- **div_seq.** z and status equal `DW_fp_div`'s for the same a, b, rnd.
  With output_mode = 0 there is no reset value: until the first operation
  completes, z and status follow the working registers and the live
  operands (as `DW_div_seq`, [dp.md](dp.md)); only output_mode = 1 resets
  them to 0.
  The handshake is the integer `_seq` family's, minus `hold`:
  - `start` = 1 at an edge begins an operation, aborting one in progress.
  - `complete` = 1 whenever no operation is in progress (also after
    reset). An operation started at edge t completes after edge
    t + num_cyc − 1 (early_start = 0) or t + num_cyc − 2 (early_start = 1:
    the first step runs in the start cycle on the live a/b). Legal
    num_cyc: 3 to 2·sig_width + 3 (the ChipWare table's upper limit).
  - input_mode = 1: a, b **and rnd** are registered at the start edge.
    input_mode = 0: they are read directly and must stay stable until
    complete (and while z is read with output_mode = 0).
  - output_mode = 1: z/status are registers loaded at completion, holding
    the last result (0 after reset). output_mode = 0: z/status are
    computed from the working registers and are valid only while
    complete = 1 after an operation.
  - rst_mode = 0 asynchronous, 1 synchronous, rst_n active low.
  - `internal_reg` is accepted and ignored (no effect on latency or
    results).
- **div / recip.** x/0 with x finite and nonzero gives ±inf with status[7].
  inf/0 gives inf without status[7]. `faithful_round` and `en_ubr_flag`
  (div, mult) are accepted and ignored: results are always correctly
  rounded, which is also faithful.
- **sqrt.** sqrt(-0) = -0. Every other negative input, including -inf,
  gives NaN with invalid.
- **addsub `op`.** 0 = add, 1 = subtract, as for `DW01_addsub`.
- **cmp.**
  - +0 == -0.
  - Any NaN gives unordered = 1 and aeqb = altb = agtb = 0.
  - zctr = 0 gives z0 = min, z1 = max; zctr = 1 swaps them (from the
    CW_fp_cmp table).
  - Equal or unordered inputs pass straight through: z0 = a, z1 = b, so
    -0/+0 and NaNs come out unchanged.
  - status0/1 describe z0/z1: zero, infinity, invalid (= either input is
    a signaling NaN) and bit 7 (= output is operand a).
- **flt2i.**
  - The value is rounded by rnd.
  - Out of range, and ±inf, saturate to the most positive / most
    negative integer with invalid and huge_int.
  - NaN gives the most positive integer with invalid.
  - Inexact is set when the rounded integer differs from a.
- **i2flt.** 0 gives +0. An integer above the format's range raises huge
  (inf or MaxNorm by mode).
- **arch_type** (dp2, dp3, dp4, sum3, sum4) is accepted and ignored.

## Architecture: sum4, dp3, dp4

These use an exact full-range fixed-point accumulator rather than the
window-and-jam alignment of sum3 / dp2. With four or more terms a
truncated window cannot round correctly in general: when the largest
terms cancel, the sign and exact size of the sum of the dropped low
parts decide the rounding, and that needs them exactly. So each finite
significand (sum4) or exact P×P product (dp3, dp4) is shifted by its
biased exponent(s) into a field whose LSB is the smallest subnormal (or
its square): P + 2^exp_width − 3 bits for sum4, 2P + 2·(2^exp_width − 3)
for products, plus two carry bits and a sign. The signed terms are added
exactly; `cip_fp_fxr` normalizes the magnitude, cuts it to P+2 bits plus a
jammed sticky bit and rounds once. Correct by construction, but the field
grows with the exponent range: 277 bits for fp32 sum4, 556 for fp32
dp3/dp4 (see the area figures in the regression summary).

## Accuracy contract: `DW_fp_exp2`, `DW_fp_exp` (library-defined)

These blocks have no `rnd` input. Their contract:

- **z is faithfully rounded.** It is one of the two floating-point
  neighbours of the exact result: within 1 ulp, never on the far side of
  either neighbour. When the exact result is representable, z is exactly
  that value. For exp2 that means integer a with an in-range result; for
  exp it means only e^0 = 1.
- **How.**
  1. a becomes a fixed-point x with Q = sig_width + 8 + clog2(sig_width
     + 5) fraction bits (exp: x = a·log2(e) through a constant multiply,
     error < 2^-(Q+1)).
  2. 2^frac(x) is computed by additive normalization: sig_width + 4
     shift-and-add steps with the constants log2(1 + 2^-i). The internal
     error is below 1/8 ulp; sampling the whole fraction grid in Python
     gave at most 0.127 half-ulp. For binary32 (sig_width 23) instead a
     128-entry table and a quadratic (`tests/fp/gen_exp2q.py`): 2^f ≈ c0 +
     c1·r + c2·r², r < 2^-7, the three terms summed as one expression (one
     compressor tree, no chain of multiplications; about a third of the
     rows' depth; the operands of the products truncated to the widths the
     error needs); error below 2^-27.9, 1/16 ulp (interpolation at
     Chebyshev nodes, 2^0 = 1 exactly). Faithful, not identical to the rows: checked on all
     2^32 binary32 inputs of exp and exp2 (0.6 % of the results differ
     from the rows', every one faithful).
  3. The result is rounded to nearest-even, with a sticky bit set whenever
     the exact result is irrational.
- **Status.**
  - inexact = the exact result is not representable.
  - huge = z is +inf from a finite a (overflow rounds to nearest, so
    MaxNorm or inf).
  - tiny = z is subnormal, or 0 from a nonzero result. It may also be
    set when z = MinNorm.
  - zero and infinity describe z.
  - invalid = signaling NaN input.
- **Specials.** f(NaN) = canonical qNaN, f(+inf) = +inf, f(-inf) = +0
  (exact). f(±0) = 1 (exact).
- **Limit.** sig_width ≤ 64: the constant table holds 72 entries of 128
  bits.
- **Checking.** The hook checks this contract against a 120-digit
  `decimal` reference (`fpref.exp_check`), not against one exact answer.
  It catches a core with too few steps (planted bug).

## Accuracy contract: `DW_fp_log2`, `DW_fp_ln` (library-defined)

Added after the 2026-10-27 run; regressed 2026-10-28.

- **z is faithfully rounded**, as for exp2/exp: one of the two
  floating-point neighbours of the exact result, and exactly the result
  where it is representable: log2 of a power of two (an integer), ln(1) =
  0. Rounding is to nearest from the internal value.
- **How** (`cip_fp_log.v`). a = u·2^E', u ∈ [1, 2) with subnormals
  normalized, and log(a) = E'·L + log(u) with L = 1 or ln 2.
  1. log(u) in fixed point: N0 = P + 7 steps of multiplicative
     normalization (constants log(1 + 2^-i) from `cip_fx_ctab`), then the
     residual d = (2 − x)/2 < 2^-N0 to first order, log(1 − d) ≈ −k·d
     (k = log2 e from the new generated `cip_fx_l2e`, or 1). The dropped
     term is below 2^-2N0.
  2. Q = 2P + 5 + clog2(N0 + 1) fraction bits keep the absolute error
     below 2^-(2P+2). That is under ¼ ulp of the smallest nonzero result,
     |log a| ≈ 2^-P at a = 1 ± 1 ulp — the case that needs about 2P bits.
     Every larger result only gains margin; E'·L and the sum are exact in
     fixed point, so there is no cancellation error.
  3. A sticky 1 is appended unless the result is exact, and
     `cip_fp_fxr` rounds once (nearest-even).
- **Evidence before the regression.** A bit-accurate Python model of the
  datapath met the contract on every input of fp(2,3), fp(3,4), fp16 and
  bfloat16, and on 3,400 fp32 inputs concentrated near 1, for both
  functions. With three fewer normalization steps (N0 = P + 4) the
  model already fails (fp16: 14 log2 and 11 ln inputs); the planted bug
  takes ten steps away (N0 = P − 3).
- **Status.** inexact = the exact result is not representable; tiny = z
  subnormal (small formats only, results near 1); zero = z is ±0 (only
  log(1)); huge never.
- **Specials** (IEEE 754): log(±0) = −inf with divide-by-zero (status[7])
  and infinity; log(+inf) = +inf; NaN → canonical qNaN (invalid for an
  sNaN); a < 0, including −inf → qNaN with invalid.
- **Parameters.** ieee_compliance, extra_prec and arch are accepted and
  ignored. sig_width ≤ 56 (the constant table has 64 entries, Q ≤ 126).
- **Checking.** `fpref.log_check` (120-digit `decimal`); the hook's new
  `fpl` input kind puts half the random vectors within a few ulps of 1 or
  of a power of two. ChipWare: `CW_fp_ln`, `CW_fp_log2` (wrappers).

## Accuracy contract: `DW_fp_sincos` (library-defined)

Added after the 2026-10-27 run; regressed 2026-10-28.

- **Function.** sin_cos = 0 sine, 1 cosine (the ChipWare table's
  encoding). pi_multiple = 1 (the template default): sin/cos(π·a);
  pi_multiple = 0: sin/cos(a), radians.
- **z is faithfully rounded**; exact where the result is representable:
  pi_multiple = 1 when 2a is an integer (0 or ±1), pi_multiple = 0 only
  for a = ±0. Exact zeros: sin(πn) and sin(±0) take the sign of a (sine
  is odd), cos(π(n+½)) = +0.
- **Specials.** NaN → canonical qNaN (invalid for an sNaN); ±inf → qNaN
  with invalid; cos(±0) = 1. Status: inexact, tiny (z subnormal: sine of
  a tiny a), zero; huge and infinity never.
- **How** (`DW_fp_sincos.v`, the datapath in `cip_fp_sincos.v`).
  1. Reduction to r = |a|/π mod 2 half turns. pi_multiple = 1: |a| mod
     2 is exact in fixed point with T + sig_width + 1 fraction bits, T =
     ⌈(P+5)/2⌉, for every |a| ≥ 2^-T. pi_multiple = 0: a Payne–Hanek
     reduction — the mantissa times a window of L = 3P + 21 bits of 1/π
     picked by the exponent (`cip_fx_invpi`, 1280 bits generated by
     `tests/fxp/gen_sctab.py`), r kept to 2P + 18 fraction bits.
  2. The guard bits for radians come from a bound, not a guess: for
     each exponent, the continued fraction of 2^(E+1)/π bounds how close
     any m·2^E (m < 2^P) can come to a multiple of π/2. Over all
     exponents the closest approach is 2^-4.65 (fp(2,3)), 2^-8.47
     (fp(3,4)), 2^-16.67 (fp16), 2^-13.25 (bfloat16), 2^-29.86 (fp32,
     E = 72) and 2^-61.54 (fp64, E = 797, the published worst case), all
     above 2^-(P+10), so the reduced angle keeps more than P+4 correct
     bits. Formats outside that list are not covered by the bound.
  3. Fold to w ∈ [0, ½]: z = ±sin(πw). Small w (< 2^-T): πw from a
     (P+4)×(P+7)-bit product (the cubic term is below 2^-(P+4)). A tiny
     sine argument uses a directly: π·a for pi_multiple = 1, and a itself
     for radians below 2^-⌈(P+5)/2⌉ (sin a = a(1−ε)). Otherwise, for
     sig_width ≤ 23, a table and a degree-2 polynomial
     (`cip_fx_sinpi`, generated by `tests/fp/gen_sinpi.py`): sin(πw) =
     w·g(w), g(w) = sin(πw)/w on 128 segments of w ∈ [0, ½) indexed by
     w's top bits (no square before the table), each the interpolation of
     g at the segment's three Chebyshev nodes (60-digit `decimal`), the
     three terms summed as one expression; w is normalized in parallel,
     so the product needs one bit of normalization. The generator
     evaluates the bit-exact datapath at every segment edge and 200,000
     points and refuses to write the file unless the error before
     rounding stays below 0.2 ulp of a binary32 result (measured 0.174;
     operands and coefficients truncated to the widths this needs),
     which covers every narrower format too. (Checked on all 2^32
     binary32 inputs, sine and cosine, pi_multiple = 1: faithful.) Above sig_width 23: a quarter-turn CORDIC as in `DW_sincos`
     with N = T + P + 4 steps (constants from `cip_fx_sctab`, now 96
     entries), absolute error below 2^-(T+P+2), relative below 2^-(P+3).
     The table path replaced the CORDIC at binary32 for depth: 43
     dependent adders became a squarer, a table, two short products and
     one product, a much shorter and smaller combinational path.
  4. A sticky 1 marks the value inexact and `cip_fp_rnd` rounds it to
     nearest-even.
- **Pipelined form (library-defined).** `cip_fp_sincos` (internal
  helper) takes `stages` S ≥ 1 and a clock and enable: S − 1 register
  ranks, latency S − 1. circt-abc does not retime by default, so the registers are
  placed inside the logic: 13 candidate cuts (after the reduction, the
  fold, inside the square, the coefficient products, g, the final
  product, before and inside the rounding — `cip_fp_rnd` is
  `cip_fp_rnd_pre` and `cip_fp_rnd_post` wired together for this — and
  after it), and for each S the ranks go to the cuts that minimize the
  longest stage under characterized relative segment delays (an exact
  partition, generated into the RTL by `tests/fp/gen_sincos_cuts.py`).
  Products cut in two are split into two partial products summed in the
  next stage (exact). Beyond 13 ranks the extra ones go after the
  rounding. `DW_fp_sincos` is the helper at S = 1. Checked: pipelined
  against combinational, every output every cycle with stalls, at 2 to
  20 stages at fp32 (both argument modes), fp16 and the CORDIC path.
- **Limits.** sig_width ≤ 58; for radians exp_width ≤ 11 (the 1/π
  constant) and the formats above.
- **Evidence before the regression.** This block's own spec check (the
  hook below, Icarus against the exact reference) was run by hand, every
  input and both sin_cos values: pi_multiple = 1 at fp(2,3), fp(3,4) and
  fp16; pi_multiple = 0 at fp(2,3), fp(3,4) and bfloat16. Zero
  mismatches. The fp16 run predates a refactor that left the
  pi_multiple = 1 datapath unchanged; fp(2,3) and fp(3,4) were rerun
  after it. fp32 has not been simulated.
- **Checking.** `fpref.sincos_pi_check` (exact reduction with `Fraction`,
  Taylor series in 125-digit `decimal`) and `fpref.sincos_rad_check`
  (reduction with a 610-digit π). The hook's `fps` input kind targets
  inputs a few ulps from k/2, tiny inputs, and for radians the hardest
  input of every exponent (`fp.hard_radians`, from the same continued
  fractions). ChipWare: `CW_fp_sincos` (wrapper).

## Verification

The spec check is `flow/hooks/fp.py` (manifest `spec_hook: fp:check`). Each
configuration is simulated in Icarus against the exact reference
`tests/fp/fpref.py`, and every bit of z and status is compared.
`fpref.py` is written from IEEE 754 with `fractions.Fraction`. Every
result is the exact real result rounded once, for any sig_width/exp_width
and all eight rnd codes. sqrt uses an integer square root, with the
inexact case placed strictly inside the open interval between two integers.

- **Reference cross-check** (`tests/fp/crosscheck.py`): fpref against
  numpy's native IEEE float16/float32/float64 arithmetic.
  - Ops: add, sub, mult, div, sqrt, float16 fma (where the float64 sum is
    exact), flt2i, i2flt and compare.
  - It compares result bits plus the hardware flags: overflow ↔ huge,
    underflow ↔ tiny & inexact, invalid, divide-by-zero.
  - **It covers round-to-nearest-even only, and only on those three
    formats.** The other modes and formats rest on the reference's
    construction and on the exhaustive tiny-format runs.
  - `crosscheck.py 50000` made 1,183,559 comparisons with 0 mismatches.
  - Every spec job also reruns a 7,000-case cross-check first.
- **Exhaustive (reported PROVEN).** When every input combination fits in
  2.2 M vectors, every operand bit pattern × every rnd code (× op / zctr)
  is simulated. This is the strongest evidence, and the only case where
  the hook reports PROVEN:

  | format (sig, exp) | exhaustive blocks |
  |---|---|
  | (2, 3) | add, sub, addsub, mult, div, recip, sqrt, mac (2,097,152 vectors), sum3 (2,097,152), cmp, flt2i (isize 5), i2flt (isize 8) |
  | (3, 4) | add, sub, addsub (1,048,576), mult, div (524,288 each), recip, sqrt, cmp, flt2i (isize 8), i2flt (isize 8) |
  | fp16 (10, 5) | recip, sqrt, flt2i (isize 16): all 65,536 inputs × 8 rnd = 524,288; i2flt (isize 16): all 65,536 integers × 8 rnd |
  | bfloat16 (7, 8) | recip, sqrt, flt2i (isize 16), i2flt (isize 16) |
  | (2, 3), (3, 4), fp16, bfloat16 | exp2, exp: every input, against the faithful-rounding contract |
  | (2, 3), (3, 4), fp16, bfloat16 | square, invsqrt: every input × 8 rnd (512, 2,048, 524,288, 524,288) |

- **Directed + random (reported SIM_PASS).** Configurations too big for
  exhaustive runs get 60,000 vectors each:
  - Half are directed: the cross product of ±0, ±inf, qNaN, sNaN, the
    smallest/largest/mid subnormal, MinNorm, MinNorm+ulp, MaxNorm, 1,
    1+ulp, 1-ulp/2, 2 and every rnd code.
  - Half are random, biased toward subnormals, specials, exponent-range
    edges, and partners near the first operand (cancellation, alignment
    by 0..P+4 binades, ±1 ulp).
  - This covers fp16, bfloat16 and fp32 for the two-operand ops, mac,
    dp2 and sum3, plus (3, 4) for mac, dp2 and sum3 and (2, 3) for dp2,
    and fp32 exp2/exp. For exp2/exp, half the random inputs are drawn
    from the non-trivial range |a| < 2^(exp_width+1).
  - In one sample, fp32 add saw 1,748 subnormal/tiny results, 292
    overflows and 2,605 invalids. fp16 mult saw 12,970 tiny, 8,989 huge
    and 9,052 subnormal outputs.
  - One-off deeper runs used `CIP_FP_VECTORS=1500000`: 1.5 M vectors each
    for sum3, dp2 and mac at (3, 4) and dp2 at (2, 3). All passed.
  - sum4, dp3 and dp4 are directed + random at all five formats (four to
    eight operands never fit exhaustively). With six or eight operands the
    special-value cross product is sampled instead of enumerated. A sixth
    of their vectors are structured cancellations (`cancel_vectors` in the
    hook): x − x, 2x − x − x, x·y − x·y, (2x)·y − x·y − x·y, ±1–2 ulp
    near-cancellations, next to small terms up to 4P+8 binades below
    (also below the subnormal grid), plus inf − inf and 0 · inf next to
    finite terms. In a 3,000-vector sample per format, 10–20 % of the
    finite cases are exact zeros, 15–30 % cancel more than P+3 leading
    bits, and 5–25 % are tiny.
  - square and invsqrt at fp32 are directed + random (60,000 vectors).
- **Multi-cycle (`DW_fp_div_seq`, manifest `spec_hook: fp:seq_check`).**
  The hook drives the clocked protocol in Icarus: inputs change at the
  falling edge, z / status / complete are sampled 1 ns before every rising
  edge (so an asynchronous reset is visible before the edge and a
  synchronous one is not). A Python model of the handshake predicts
  every sample; every completed result is compared with `fpref.div`, and
  complete on every cycle.
  - Operations: every (a, b, rnd) at (2, 3) (32,768) and (3, 4) (524,288),
    shuffled; 60,000 directed + random (including x/0, 0/0, inf/inf,
    subnormal quotients) at fp16 and fp32.
  - Between them: aborts (start while busy, including at the completing
    edge), idle gaps, reset pulses mid-operation, and, with input_mode = 1,
    random a/b/rnd on the pins while busy. With input_mode = 0 the
    operands stay on the pins until one cycle after completion, then
    sometimes move (the result is then a don't care).
  - output_mode = 1: the held z/status is checked on every cycle,
    including 0 after reset and the previous result during the next
    operation. output_mode = 0: checked while complete = 1 and the
    operands are unchanged.
  - Every listed operation must have been compared at least once, else
    the check fails as vacuous. Reported SIM_PASS even when every
    (a, b, rnd) was covered, because the protocol sequences are random.
- **Netlist.** As for every block, `flow/job.py` synthesizes each
  configuration on SKY130 HD and Nangate45 and checks the netlist
  against the RTL.
  - Formally (SAT) for the tiny formats, and for fp16/bfloat16
    add/sub/addsub/cmp/flt2i/i2flt.
  - The rest are `sim_only`: fp32 everywhere, and fp16/bfloat16 of
    mult/div/recip/sqrt/mac/dp2/sum3/exp/exp2/square/invsqrt/sum4/dp3/dp4
    and fp16 div_seq.
  - SAT does not finish (300 s) on the full-range accumulators of sum4,
    dp3 and dp4 even at (2, 3) / (3, 4) (one exception: sum4 (2, 3) on
    Nangate45 proved); those fall back to gate-level simulation.
  - `DW_fp_div_seq` takes the standard sequential path:
    equiv_induct, else an 8-cycle bounded proof from reset (BOUNDED(8))
    plus a 20,000-cycle gate-level simulation with start biased to 0.15.
    Every register is reset, so no output needs a dont_care mask. In the
    latest run induction closed (PASS) for (2, 3) num_cyc = 4 on both
    libraries; the other tiny configurations are BOUNDED(8) + gate sim. They get gate-level
    simulation: 20,000 vectors for the light blocks, 5,000 for the heavy
    ones, 3,000 for exp/exp2. Icarus needs about 10 minutes for 20,000
    vectors through an fp32 divider netlist.
- **Latest run** (`results/agents/fam_fp/summary.md`): 244/244 jobs passed.
  - Spec: 40 PROVEN (exhaustive), 37 SIM_PASS.
  - Netlist: 94 formally equivalent, 66 sim_only with gate-level
    simulation passing.
  - The 13 ChipWare wrappers are smoke-tested at their fp32 defaults on
    sky130hd. Seven of them (div, exp, exp2, mac, mult, recip, sqrt) hit
    the 300 s SAT timeout and passed by gate-level simulation instead.
- **Second batch** (sum4, dp3, dp4, square, invsqrt, div_seq and the
  CW_fp_div_seq smoke test; `regress.py --only ...`): 97/97 jobs passed.
  - Spec: 8 PROVEN (square, invsqrt exhaustive at (2, 3), (3, 4), fp16,
    bfloat16), 24 SIM_PASS (sum4/dp3/dp4 at five formats and square /
    invsqrt fp32, 60,000 vectors each; div_seq at seven configurations).
    One-off `CIP_FP_VECTORS=1500000` runs of sum4, dp3 and dp4 at (2, 3)
    and (3, 4) also passed.
  - Netlist: 9 formally equivalent (square, invsqrt tiny formats, sum4
    (2, 3) Nangate45), 2 PASS by induction (div_seq), 8 BOUNDED(8) + gate
    sim (div_seq), 11 SAT TIMEOUT + gate sim (sum4/dp3/dp4 tiny formats),
    34 sim_only + gate sim, CW_fp_div_seq TIMEOUT + gate sim.
  - Area (Nangate45, um², one instance each; synthesis is not
    deterministic): fp32 sum4 19,557, dp3 43,467, dp4 55,769 (dp2: 12,127),
    square 3,977 (mult: 5,071), invsqrt 11,806, div_seq (num_cyc = 9)
    3,886 (div: 5,883). fp16: sum4 2,912, dp3 6,932, dp4 9,009, square
    950, invsqrt 3,030, div_seq 1,653. The accumulator blocks are large at
    exp_width = 8 (bfloat16 sum4 17,308): the price of exact accumulation.
- **Planted bugs** (`tests/controls.d/fp.yaml`): 14 one-line bugs, each
  checked to make its spec job FAIL:
  - RNE tie rule
  - tininess before rounding
  - exact-zero sign under RDN (sub, dp2)
  - divider sticky
  - mac jam bit
  - sqrt odd exponent
  - cmp ±0
  - flt2i overflow bound
  - i2flt isign
  - fp16 ties-away mode (caught by random vectors)
  - sum3 far-operand jam
  - exp2 too few shift-and-add steps
  - exp inexact sticky
- **Planted bugs for the second batch** (12, all caught by the spec check):
  - sum4: exact-zero sign ignores the fourth operand (3, 4); accumulator
    bits below the round bit not jammed into sticky (`cip_fp_fxr`, fp16)
  - dp3: +inf and −inf products do not give NaN
  - dp4: 0 · inf missed in the fourth product; accumulator one carry bit
    short (fp16: caught by 1 of 60,000 vectors, a sum of four near-MaxNorm
    products)
  - square: spurious sticky after the normalizing shift (fp16, exhaustive)
  - invsqrt: division remainder dropped from sticky (fp16, exhaustive);
    odd/even exponent compensation swapped
  - div_seq: early_start latency off by one; rst_mode = 1 reset acting
    asynchronously; remainder dropped from sticky; input_mode = 1 operand
    register reloading every cycle

## Not implemented

- The other sequential FP variants (`_pipe`, and `_seq` other than
  `DW_fp_div_seq` / `CW_fp_div_seq`).
- **ieee_compliance = 0 flush semantics.** See above: it behaves like 1.
- **Unconfirmed against the vendor parts.** The rnd and status encodings
  come from a public Synopsys document for the predecessor library.
  Everything marked library-defined is this library's own choice.
