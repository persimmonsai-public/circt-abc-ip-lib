# DW_fp_flt2i — IEEE 754 float to two's complement integer converter

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_flt2i.v`, `rtl/dw/cip_fp_dec.v` |
| ChipWare | [CW_fp_flt2i](CW_fp_flt2i.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_flt2i_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Converts an IEEE 754 value to an `isize`-bit two's complement integer, rounded by `rnd`. Out-of-range values and infinities saturate. The interface follows the Verilog template, which has a fourth parameter `ieee_compliance` that the VHDL template lacks.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `isize` | 32 | Integer width in bits. |
| `ieee_compliance` | 0 | Accepted; 0 behaves like 1 (full IEEE 754, library-defined). |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | Operand: sign, biased exponent, fraction. |
| `rnd` | input | 3 | Rounding mode (encoding under Behaviour). |
| `z` | output | `isize` | Two's complement integer result. |
| `status` | output | 8 | Status flags (layout under Behaviour). |

## Behaviour

- rnd encoding (library-defined, may differ from the vendor's; doc/families/fp.md): 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0.
- status (library-defined): bit 0 = the integer is 0, bit 2 invalid, bit 5 inexact (rounded integer differs from a), bit 6 huge_int; other bits 0.
- Out of range (the rounded value does not fit in `isize` bits) and ±inf saturate to the most positive / most negative integer with invalid and huge_int.
- NaN gives the most positive integer with invalid (huge_int not set).
- ieee_compliance = 0 behaves like 1 (library-defined).

## Implementation

- Decode a (`cip_fp_dec`), shift the significand into an integer field with P+1 fraction bits (|a| < 1/2 and |a| ≥ 2^isize handled separately).
- Round with guard and sticky bits by the rnd mode; the rounded and (for negative a) negated integer is one increment, (ip XOR s) + (inc XOR s), and the overflow check (against 2^(isize−1)) and the zero flag use the truncated integer and the increment directly, in parallel with it.
- Does not use the shared rounder `cip_fp_rnd`. Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`). Each configuration is simulated in Icarus against the exact reference `tests/fp/fpref.py` (`fpref.flt2i`, written from IEEE 754 with `fractions.Fraction`); every bit of z and status is compared. Every spec job first reruns a 7,000-case cross-check of fpref against numpy (`tests/fp/crosscheck.py`).
- Exhaustive (reported PROVEN) at (2, 3) isize 5, (3, 4) isize 8, fp16 isize 16 (65,536 inputs × 8 rnd) and bfloat16 isize 16. fp32 isize 32: directed + random (reported SIM_PASS).
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp32). Gate-level simulation uses 20,000 vectors (manifest `vectors`).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, isize=5, ieee_compliance=1 | PROVEN | PASS / PASS | 63 / 376.6 um² |
| sig_width=3, exp_width=4, isize=8, ieee_compliance=1 | PROVEN | PASS / PASS | 94 / 595.6 um² |
| sig_width=10, exp_width=5, isize=16, ieee_compliance=1 | PROVEN | PASS / PASS | 198 / 1386.3 um² |
| sig_width=7, exp_width=8, isize=16, ieee_compliance=1 | PROVEN | PASS / PASS | 217 / 1401.3 um² |
| sig_width=23, exp_width=8, isize=32, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 416 / 3076.7 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_flt2i.v`: positive overflow off by one (2^(isize-1) not saturated) — run on this block at (3, 4), isize = 8.

## Example

```verilog
DW_fp_flt2i #(.sig_width(23), .exp_width(8), .isize(32), .ieee_compliance(1)) u0 (
  .a(a), .rnd(rnd), .z(z), .status(status));
```
