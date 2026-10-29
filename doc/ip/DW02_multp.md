# DW02_multp — partial-product multiplier (carry-save output pair)

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW02_multp.v` |
| ChipWare | [CW_multp](CW_multp.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_multp_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Multiplies `a` by `b` and returns the product as two partial products whose sum is the product: `out0 + out1 == a * b (mod 2^out_width)`. With `tc = 1` the operands are two's complement and the product is sign-extended to `out_width`. Ports of this block are lowercase, matching the public interface.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` |
| `b_width` | 8 | width of `b` |
| `out_width` | 18 | width of `out0` and `out1` |
| `verif_en` | 2 | simulation-only; accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `a` | input | `a_width` | multiplicand |
| `b` | input | `b_width` | multiplier |
| `tc` | input | 1 | 0 = unsigned, 1 = two's complement |
| `out0` | output | `out_width` | partial product (sum vector) |
| `out1` | output | `out_width` | partial product (carry vector) |

## Behaviour

- Only `out0 + out1` (mod 2^`out_width`) is specified and checked; which of the many valid (`out0`, `out1`) pairs comes out is implementation defined (library-defined: carry-save reduction of the partial products).
- With `tc = 1`, `a` is sign-extended to `out_width` and the row for `b`'s sign bit is negated (b = -b[n-1]*2^(n-1) + rest).

## Implementation

- One partial-product row per bit of `b` (`a` shifted by the bit position), each folded into a (sum, carry) pair by a row of 3:2 compressors; `out0` = final sum vector, `out1` = final carry vector.
- No final carry-propagate adder: the caller adds `out0` and `out1`.
- Also instantiated by `DW_squarep`.

## Verification

- Spec: `tests/spec/comb_chk.v` module `DW02_multp_chk`: the block is instantiated next to an independent model and `ok` is proven for all inputs by SAT (manifest `kind: comb`); the 12x12 config is `sim_only` and gets 4000 random vectors instead. The checker compares `out0 + out1` with `$signed(a) * $signed(b)` (tc = 1) or `a * b` (tc = 0) at `out_width` bits.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, out_width=18 | PROVEN | PASS / PASS | 298 / 1983.2 um^2 |
| a_width=12, b_width=12, out_width=26 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 687 / 4717.0 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

## Example

```verilog
DW02_multp #(.a_width(8), .b_width(8), .out_width(18)) u0 (
  .a(a), .b(b), .tc(tc), .out0(out0), .out1(out1));
```
