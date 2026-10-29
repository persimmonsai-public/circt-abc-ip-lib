# DW_div — combinational integer divider with remainder or modulus

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_div.v` |
| ChipWare | [CW_div](CW_div.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_div_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Divides `a` by `b`, returning `quotient` and either the remainder or the modulus, plus a `divide_by_0` flag. `tc_mode` selects unsigned or two's complement operands; in signed mode the quotient rounds toward zero. `rem_mode` selects a remainder with the sign of `a` (Verilog `%`) or a modulus with the sign of `b`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` and `quotient` |
| `b_width` | 8 | width of `b` and `remainder` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement |
| `rem_mode` | 1 | 1 = remainder (sign of `a`), 0 = modulus (sign of `b`) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | dividend |
| `b` | input | `b_width` | divisor |
| `quotient` | output | `a_width` | quotient |
| `remainder` | output | `b_width` | remainder (`rem_mode = 1`) or modulus (`rem_mode = 0`) |
| `divide_by_0` | output | 1 | `b == 0` |

## Behaviour

- Library-defined, divide by zero: `quotient` = all ones (unsigned) or saturated by the sign of `a` (signed: most negative value if `a < 0`, else most positive); `remainder` = the low `b_width` bits of `a` (sign-extended in signed mode).
- Library-defined, `rem_mode = 0`: the modulus takes the sign of `b` (floor semantics); when the remainder is nonzero and the signs differ, `b` is added to it. `a == quotient*b + modulus` is then not guaranteed.
- `rem_mode = 1`: remainder takes `a`'s sign, as Verilog `%`.
- Signed overflow (most negative `a` divided by -1): not specified; the result is the low `a_width` bits of the exact quotient (the checker compares `q[a_width-1:0]`).

## Implementation

- Operands converted to magnitudes, then an unsigned restoring array divider: one subtract-and-select row per quotient bit, so no divide operator reaches the synthesis flow.
- Signs are re-applied to quotient and remainder afterwards; the modulus fix-up adds `b`.
- Also instantiated by `DW_div_pipe`, `DW_lp_piped_div` and the native ChipWare block `CW_div_sat` ([CW_div_sat](CW_div_sat.md)).

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW_div_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`); the 32/16 config is `sim_only`, and the 16/8 config fell back to simulation after the SAT timeout. The checker is a 64-bit integer model using Verilog `/` and `%`.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, tc_mode=0, rem_mode=1 | PROVEN | PASS / PASS | 170 / 1044.8 um^2 |
| a_width=8, b_width=8, tc_mode=1, rem_mode=1 | PROVEN | PASS / PASS | 228 / 1482.7 um^2 |
| a_width=8, b_width=4, tc_mode=1, rem_mode=0 | PROVEN | PASS / PASS | 156 / 1032.2 um^2 |
| a_width=16, b_width=8, tc_mode=0, rem_mode=1 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 468 / 3074.2 um^2 |
| a_width=32, b_width=16, tc_mode=1, rem_mode=1 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2415 / 16453.3 um^2 |

`CW_div` accepts and ignores `arch` (family page).

Planted bugs (`flow/controls.py`):

- Spec: `DW_div.v`, config a_width=8, b_width=4, tc_mode=1, rem_mode=0: `(rem_s + b)` changed to `(rem_s - b)` ("wrong modulus fix-up").
- Netlist: one gate swapped in the sky130hd netlist of config `a_width8_b_width8_tc_mode1_rem_mode1` (NETLIST_BUGS).

## Example

```verilog
DW_div #(.a_width(8), .b_width(8), .tc_mode(0), .rem_mode(1)) u0 (
  .a(a), .b(b), .quotient(q), .remainder(r), .divide_by_0(dz));
```
