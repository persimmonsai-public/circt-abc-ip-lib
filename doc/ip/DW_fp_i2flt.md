# DW_fp_i2flt — integer to IEEE 754 float converter

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_i2flt.v`, `rtl/dw/cip_fp_lzc.v`, `rtl/dw/cip_fp_rnd.v`, `rtl/dw/cip_fp_rsh.v` |
| ChipWare | [CW_fp_i2flt](CW_fp_i2flt.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_i2flt_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Converts an `isize`-bit integer to IEEE 754 floating point, rounded by `rnd`. `isign` = 1 treats the input as two's complement, 0 as unsigned.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | Fraction (stored significand) bits. |
| `exp_width` | 8 | Biased exponent bits. |
| `isize` | 32 | Integer width in bits. |
| `isign` | 1 | 1 = a is two's complement; 0 = unsigned. |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `isize` | Integer input. |
| `rnd` | input | 3 | Rounding mode (encoding under Behaviour). |
| `z` | output | `sig_width+exp_width+1` | Result. |
| `status` | output | 8 | Status flags (layout under Behaviour). |

## Behaviour

- rnd encoding (library-defined, may differ from the vendor's; doc/families/fp.md): 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0.
- status[7:0] (library-defined bit positions and semantics, may differ from the vendor's): bit 0 zero, 1 infinity, 2 invalid, 3 tiny, 4 huge, 5 inexact, 6 huge_int, 7 block-specific.
- Overflow gives ±inf or ±MaxNorm by mode: RTZ gives MaxNorm, RUP gives MaxNorm for negative results, RDN for positive results, all other modes inf.
- 0 converts to +0 (library-defined).
- An integer above the format's range raises huge (inf or MaxNorm by mode).
- status: bit 0 zero, bit 1 infinity, bit 3 tiny, bit 4 huge, bit 5 inexact; invalid, bit 6 and bit 7 are 0.
- There is no `ieee_compliance` parameter.

## Implementation

- Take the magnitude (negating when isign = 1 and the MSB is set), normalize by leading-zero count (`cip_fp_lzc`).
- Round with the shared rounder `cip_fp_rnd` (built without its subnormal and overflow logic when isize + 2 <= bias, e.g. 32-bit integers to fp32: such integers are always normal numbers). Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`). Each configuration is simulated in Icarus against the exact reference `tests/fp/fpref.py` (`fpref.i2flt`, written from IEEE 754 with `fractions.Fraction`); every bit of z and status is compared. Every spec job first reruns a 7,000-case cross-check of fpref against numpy (`tests/fp/crosscheck.py`).
- Exhaustive (reported PROVEN) at (2, 3) isize 8, (3, 4) isize 8, fp16 isize 16 (all 65,536 integers × 8 rnd) and bfloat16 isize 16. fp32 isize 32: directed + random (reported SIM_PASS).
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp32). Gate-level simulation uses 20,000 vectors (manifest `vectors`).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, isize=8, isign=1 | PROVEN | PASS / PASS | 215 / 1377.6 um² |
| sig_width=3, exp_width=4, isize=8, isign=0 | PROVEN | PASS / PASS | 229 / 1346.3 um² |
| sig_width=10, exp_width=5, isize=16, isign=1 | PROVEN | PASS / PASS | 523 / 3105.5 um² |
| sig_width=7, exp_width=8, isize=16, isign=0 | PROVEN | PASS / PASS | 424 / 2707.6 um² |
| sig_width=23, exp_width=8, isize=32, isign=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1164 / 6955.4 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_i2flt.v`: isign ignored (unsigned input treated as signed) — run on this block at (3, 4), isize = 8, isign = 0.
- `cip_fp_rnd.v`: RNE ties round down instead of to even — run on `DW_fp_add` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: tininess detected before rounding — run on `DW_fp_mult` (2, 3); shared rounder used by this block.
- `cip_fp_rnd.v`: rnd = 4 (ties away) behaves like nearest-even — run on `DW_fp_add` fp16 (10, 5), caught by random vectors; shared rounder used by this block.

## Example

```verilog
DW_fp_i2flt #(.sig_width(23), .exp_width(8), .isize(32), .isign(1)) u0 (
  .a(a), .rnd(rnd), .z(z), .status(status));
```
