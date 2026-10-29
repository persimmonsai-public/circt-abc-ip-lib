# DW_fp_sum3 — IEEE 754 fused three-operand adder, z = a + b + c

[Index](README.md) · [Family: Floating point](../families/fp.md)

| | |
|---|---|
| Family | fp |
| RTL | `rtl/dw/DW_fp_sum3.v` plus `cip_fp_dec`, `cip_fp_rsh`, `cip_fp_lzc`, `cip_fp_rnd` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fp_sum3_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes z = a + b + c on IEEE 754 binary floating-point words of
`sig_width+exp_width+1` bits. The operation is fused: the exact sum is
rounded once, by `rnd`. An 8-bit `status` describes the result.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | accepted; 0 behaves like 1 (library-defined) |
| `arch_type` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `sig_width+exp_width+1` | operand |
| `b` | input | `sig_width+exp_width+1` | operand |
| `c` | input | `sig_width+exp_width+1` | operand |
| `rnd` | input | 3 | rounding mode |
| `z` | output | `sig_width+exp_width+1` | a + b + c |
| `status` | output | 8 | status flags |

## Behaviour

- Fused single rounding (library-defined).
- `rnd` encoding: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
  -inf, 4 nearest ties-away, 5 away from zero; 6 and 7 behave like 0
  (library-defined; may differ from the vendor's encoding).
- `status`: bit 0 zero, 1 infinity, 2 invalid, 3 tiny (after rounding),
  4 huge, 5 inexact; bits 6 and 7 are 0. Semantics library-defined.
- Exact zero sums: when all three operands have the same sign (so all are
  zeros of that sign), z keeps that sign, also when rnd = 3. Every other
  exact zero sum is +0, or -0 when rnd = 3.
- +inf and -inf operands together give NaN with invalid. NaN results are
  the canonical quiet NaN; sNaN operands raise invalid.
- Overflow gives ±inf or ±MaxNorm by mode, as for the whole family.
- `ieee_compliance = 0` behaves like 1; `arch_type` is accepted and ignored
  (library-defined).

## Implementation

- Order the operands by magnitude, x ≥ y ≥ w. x and y are placed exactly in
  a window reaching 2P+6 bits below x's LSB; w is aligned into it and its
  bits below the window are jammed into a sticky bit (window-and-jam
  alignment).
- When y lies more than P+3 binades below x, y + w is replaced by one
  jammed bit carrying y's sign. When y = -x exactly, the result is w itself.
- Signed sum, normalize (`cip_fp_lzc`), round once in `cip_fp_rnd`.
  Purely combinational.

## Verification

- Spec hook `fp:check` (`flow/hooks/fp.py`) against `fpref.sum3`
  (`tests/fp/fpref.py`). Exhaustive at (2, 3) (2,097,152 vectors); 60,000
  directed + random vectors elsewhere. A one-off `CIP_FP_VECTORS=1500000`
  run at (3, 4) also passed.
- Manifest configurations (2026-10-27 run, local `results/summary.md`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=2, exp_width=3, ieee_compliance=1 | PROVEN | PASS / PASS | 948 / 6259.8 um² |
| sig_width=3, exp_width=4, ieee_compliance=1 | SIM_PASS | PASS / PASS | 1202 / 7667.4 um² |
| sig_width=10, exp_width=5, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2654 / 17533.1 um² |
| sig_width=7, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2069 / 14292.5 um² |
| sig_width=23, exp_width=8, ieee_compliance=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 5699 / 37943.9 um² |

- Planted bugs (`tests/controls.d/fp.yaml`):
  - (3, 4), `DW_fp_sum3.v`: far operands y + w dropped instead of jammed
    into sticky (caught).
  - Shared `cip_fp_rnd.v` bugs (RNE ties, tininess before rounding, rnd = 4),
    run on `DW_fp_add` / `DW_fp_mult`.

## Example

```verilog
DW_fp_sum3 #(.sig_width(23), .exp_width(8), .ieee_compliance(0), .arch_type(0)) u0 (
  .a(a), .b(b), .c(c), .rnd(rnd), .z(z), .status(status));
```
