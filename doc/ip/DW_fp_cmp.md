# DW_fp_cmp — IEEE 754 floating-point comparator with min/max outputs

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_cmp.v`, `rtl/dw/cip_fp_dec.v` |
| ChipWare | [CW_fp_cmp](CW_fp_cmp.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_cmp_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Compares two IEEE 754 operands and reports a == b, a < b, a > b and unordered. It also outputs the minimum and maximum of a and b on `z0`/`z1`, in an order selected by `zctr`, with a status byte describing each output.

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
| `zctr` | input | 1 | 0: z0 = min, z1 = max; 1: z0 = max, z1 = min. |
| `aeqb` | output | 1 | a == b (+0 == -0); 0 when unordered. |
| `altb` | output | 1 | a < b; 0 when unordered. |
| `agtb` | output | 1 | a > b; 0 when unordered. |
| `unordered` | output | 1 | Either input is a NaN. |
| `z0` | output | `sig_width+exp_width+1` | min(a, b) (zctr = 0) or max(a, b) (zctr = 1). |
| `z1` | output | `sig_width+exp_width+1` | max(a, b) (zctr = 0) or min(a, b) (zctr = 1). |
| `status0` | output | 8 | Status of z0. |
| `status1` | output | 8 | Status of z1. |

## Behaviour

- +0 == -0: aeqb = 1, altb = agtb = 0.
- Any NaN input gives unordered = 1 and aeqb = altb = agtb = 0.
- zctr encoding from the `CW_fp_cmp` table: zctr = 0 gives z0 = min, z1 = max; zctr = 1 swaps them.
- Library-defined: when the inputs are equal or unordered the operands pass straight through (z0 = a, z1 = b), so -0/+0 and NaNs come out unchanged (no canonical NaN here).
- Library-defined: status0/status1 describe z0/z1: bit 0 zero, bit 1 infinity, bit 2 invalid (= either input is a signaling NaN), bit 7 = "this output is operand a"; bits 3-6 are 0.
- ieee_compliance = 0 behaves like 1 (library-defined).
- `CW_fp_cmp`'s `quieten_nans` parameter is accepted and ignored by the wrapper; NaNs always pass through unchanged.

## Implementation

- Decodes both operands (`cip_fp_dec`) for zero/inf/NaN/sNaN.
- Ordering from the sign bits and an unsigned compare of the magnitude fields; a swap signal (`zctr ? altb : agtb`) selects z0/z1.
- Purely combinational.

## Verification

- Spec check: `flow/hooks/fp.py` `check` (manifest `spec_hook: fp:check`). Each configuration is simulated in Icarus against the exact reference `tests/fp/fpref.py` (`fpref.cmp`); every bit of aeqb, altb, agtb, unordered, z0, z1, status0 and status1 is compared. Every spec job first reruns a 7,000-case cross-check of fpref against numpy (`tests/fp/crosscheck.py`).
- Exhaustive (reported PROVEN) at (2, 3) (8,192 vectors) and (3, 4) (131,072 vectors): every operand pair × zctr. fp16, bfloat16 and fp32: 60,000 directed + random vectors (reported SIM_PASS).
- Netlist check: `flow/job.py` synthesizes each configuration on SKY130 HD and Nangate45 and checks the netlist against the RTL formally (SAT), or by gate-level simulation for the `sim_only` configurations (fp32). Gate-level simulation uses 20,000 vectors (manifest `vectors`).

### Manifest configurations

Numbers are from the 2026-10-27 regression run (`results/summary.md`; `results/` is a local, uncommitted directory).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 57 / 419.2 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | PROVEN | PASS / PASS | 73 / 521.8 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | PASS / PASS | 119 / 892.1 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | PASS / PASS | 117 / 879.6 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 217 / 1669.1 um² |

### Planted bugs (`tests/controls.d/fp.yaml`)

- `DW_fp_cmp.v`: +0 and -0 compare unequal (`aeqb` without the both-zero term) — run on this block at (2, 3).

## Example

```verilog
DW_fp_cmp #(.sig_width(23), .exp_width(8), .ieee_compliance(1)) u0 (
  .a(a), .b(b), .zctr(zctr), .aeqb(aeqb), .altb(altb), .agtb(agtb),
  .unordered(unordered), .z0(z0), .z1(z1), .status0(status0), .status1(status1));
```
