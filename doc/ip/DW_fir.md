# DW_fir — direct-form FIR filter with serially loaded coefficients

[Index](README.md) · [Family: Filter (FIR and IIR)](../families/filt.md)

| | |
|---|---|
| Family | filt |
| RTL | `rtl/dw/DW_fir.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | [CW_fir](CW_fir.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fir_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

An `order`-tap FIR filter that produces one output per clock: at every rising edge `data_out` is loaded with `init_acc_val` + Σ c[k]·x[k], where x[0] is the current `data_in` and x[k] the sample k edges ago. Coefficients are loaded serially through a shift chain (`coef_shift_en`, `coef_in`) and the last one appears on `coef_out`, so several filters can be chained. `tc` selects two's complement or unsigned data and coefficients.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 8 | width of `data_in` |
| `coef_width` | 8 | width of each coefficient |
| `data_out_width` | 16 | width of `data_out` and `init_acc_val` |
| `order` | 6 | number of taps (coefficients) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | asynchronous reset, active low |
| `coef_shift_en` | input | 1 | 1: shift `coef_in` into the coefficient chain at this edge |
| `tc` | input | 1 | 1: two's complement data and coefficients; 0: unsigned |
| `data_in` | input | `data_in_width` | input sample |
| `coef_in` | input | `coef_width` | serial coefficient input |
| `init_acc_val` | input | `data_out_width` | initial value added to the sum |
| `data_out` | output | `data_out_width` | filter output (registered) |
| `coef_out` | output | `coef_width` | c[`order`−1], for chaining |

## Behaviour

- Coefficients (library-defined): a shift chain; `coef_shift_en` = 1 at an edge loads c[0] from `coef_in` and moves c[k−1] to c[k]; `coef_out` = c[`order`−1]. The coefficient shifted in first ends in c[`order`−1] and weights the oldest sample.
- Filtering (library-defined): at every edge `data_out` ← `init_acc_val` + Σ c[k]·x[k], x[0] = `data_in` now, x[k] = `data_in` k edges ago, using the coefficients before that edge's shift.
- `tc` = 1 (library-defined): two's complement data and coefficients, products sign-extended; sum mod 2^`data_out_width`.
- `rst_n` (library-defined, from the ChipWare table): asynchronous, active low; clears coefficients, samples and `data_out`.

## Implementation

- Direct form: one `DW02_mult` per tap (TC = `tc`), each product extended and added in a chain of adders starting from `init_acc_val`, in front of the `data_out` register.
- A sample delay line of `order`−1 registers and an `order`-entry coefficient shift register. circt-abc's default flow does not retime ([retiming](../retiming.md)), so a transposed form would give no speed benefit (family page).

## Verification

- Spec: reference model `DW_fir_ref` in `tests/spec/filt_ref.v` (sample and coefficient arrays, sums in wide signed integers), compared cycle by cycle by random simulation, driven by the memory family's phased hook `mem:spec` (`flow/hooks/mem.py`) for its `x_sticky` inputs, which hold for random stretches as they would in use.
- Manifest: `x_sticky` `tc` 0.01, `init_acc_val` 0.05; bias `coef_shift_en` 0.2.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, coef_width=8, data_out_width=18, order=6 (`sim_only`) | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 3042 / 23431.2 um² |
| data_in_width=4, coef_width=5, data_out_width=9, order=2 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 298 / 2487.4 um² |
| data_in_width=6, coef_width=3, data_out_width=14, order=9 (`sim_only`) | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1453 / 11285.8 um² |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| data_in_width=4, coef_width=5, data_out_width=9, order=2 | `rtl/dw/DW_fir.v` | `wire [XW:0] pe = {{(XW+1-P){tc & p[P-1]}}, p};` → `wire [XW:0] pe = {{(XW+1-P){1'b0}}, p};` | products never sign-extended |
| data_in_width=6, coef_width=3, data_out_width=14, order=9 | `rtl/dw/DW_fir.v` | `assign coef_out = c[(order-1)*CW +: CW];` → `assign coef_out = c[CW-1:0];` | coef_out taken from the first coefficient |

## Example

```verilog
DW_fir #(.data_in_width(8), .coef_width(8), .data_out_width(16), .order(6)) u0 (
  .clk(clk), .rst_n(rst_n), .coef_shift_en(coef_shift_en), .tc(tc),
  .data_in(data_in), .coef_in(coef_in), .init_acc_val(init_acc_val),
  .data_out(data_out), .coef_out(coef_out));
```
