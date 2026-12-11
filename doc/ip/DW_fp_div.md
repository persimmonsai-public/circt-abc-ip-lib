# DW_fp_div — IEEE 754 floating-point divider

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_div.v`, `rtl/dw/cip_fp_dec.v`, `rtl/dw/cip_fp_norm.v`, `rtl/dw/cip_fp_lzc.v`, `rtl/dw/cip_fp_divq.v`, `rtl/dw/cip_fp_rnd.v`, `rtl/dw/cip_fp_rsh.v` |
| ChipWare | [CW_fp_div](CW_fp_div.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_div_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a / b for IEEE 754 operands, rounded once by `rnd`. The result is always correctly rounded. status[7] flags division of a finite nonzero value by zero.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `ieee_compliance` | 0 | Accepted; 0 behaves like 1 (full IEEE 754, library-defined). |
| `faithful_round` | 0 | Accepted and ignored: the result is always correctly rounded (which is also faithful). |
| `en_ubr_flag` | 0 | Accepted and ignored. |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | Dividend: sign, biased exponent, fraction. |
| `b` | input | `sig_width+exp_width+1` | Divisor: sign, biased exponent, fraction. |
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
- status[7] (library-defined) = divide by zero: finite nonzero a / ±0 gives ±inf with status[7] and infinity.
- inf / 0 gives inf without status[7].
- 0/0 and inf/inf give the canonical NaN with invalid.
- 0 / x and x / inf give a signed zero; the result sign is sign(a) XOR sign(b).
- status[6] is 0.

## Implementation

- Normalize subnormal operands (`cip_fp_norm`).
- Significand division with a remainder sticky bit (`cip_fp_divq`, K = P + 1 fraction bits, P = sig_width + 1): radix-2 SRT with a carry-save partial remainder, so a quotient row has no carry chain (digit selection from a 4-bit estimate, one 3:2 row, the +1 and -1 digits kept as two vectors). Overlapped selection: each row's digit is selected for all three digits of the previous row in parallel and picked by it, so the recurrence per row is a multiplexer. At the end Q and Q - 1 are formed in parallel with the remainder's sign, and the sticky bit is a carry-free zero test of the carry-save remainder.
- Normalize the quotient by one bit if needed, then round with the shared rounder `cip_fp_rnd`.
- Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`). Each configuration is simulated in Icarus against the exact reference `tests/fp/fpref.py` (`fpref.div`, written from IEEE 754 with `fractions.Fraction`); every bit of z and status is compared. Every spec job first reruns a 7,000-case cross-check of fpref against numpy (`tests/fp/crosscheck.py`).
- Exhaustive (reported PROVEN) at (2, 3) (32,768 vectors) and (3, 4) (524,288 vectors): every operand pair × every rnd code. fp16, bfloat16 and fp32: 60,000 directed + random vectors (reported SIM_PASS).
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp16, bfloat16, fp32). Gate-level simulation uses 5,000 vectors (manifest `vectors`).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 314 / 1861.8 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 446 / 2735.1 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1477 / 9313.9 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1035 / 6725.2 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 4939 / 32054.5 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_div.v`: division remainder dropped from the sticky bit — run on this block at (2, 3).
- `cip_fp_rnd.v`: RNE ties round down instead of to even — run on `DW_fp_add` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: tininess detected before rounding — run on `DW_fp_mult` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: rnd = 4 (ties away) behaves like nearest-even — run on `DW_fp_add` fp16 (10, 5), caught by random vectors; shared rounder used by this block.

## Example

```verilog
DW_fp_div #(.sig_width(23), .exp_width(8), .ieee_compliance(1),
            .faithful_round(0), .en_ubr_flag(0)) u0 (
  .a(a), .b(b), .rnd(rnd), .z(z), .status(status));
```
