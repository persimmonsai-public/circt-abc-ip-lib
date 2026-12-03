# DW_iir_sc — second-order IIR filter with constant (parameter) coefficients

[Index](README.md) · [Family: Filter (FIR and IIR)](../families/filt.md)

| | |
|---|---|
| Family | filt |
| RTL | `rtl/dw/DW_iir_sc.v`, `rtl/dw/cip_iir.v` |
| ChipWare | [CW_iir_sc](CW_iir_sc.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_iir_sc_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

A biquad (second-order) IIR filter in direct form II whose five coefficients are parameters (`A1_coef` … `B2_coef`; the defaults of `A1_coef`, `B1_coef` and `B2_coef` are negative). It ties the shared helper `cip_iir`'s coefficient inputs to these constants and lets synthesis fold them. Arithmetic, clamping and `saturation` are as DW_iir_dc; `rst_n` is synchronous for this block.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 4 | width of `data_in` (two's complement integer) |
| `data_out_width` | 6 | width of `data_out` |
| `frac_data_out_width` | 0 | Fo: fraction bits of `data_out` |
| `feedback_width` | 8 | width of the state w (two's complement integer) |
| `max_coef_width` | 4 | coefficient width |
| `frac_coef_width` | 0 | Fc: fraction bits of the coefficients |
| `saturation_mode` | 1 | 0: `saturation` per sample; 1: sticky since reset/init |
| `out_reg` | 1 | 1: registered `data_out`/`saturation`; 0: combinational |
| `A1_coef` | -2 | constant coefficient A1 (two's complement, `max_coef_width` bits) |
| `A2_coef` | 3 | constant coefficient A2 (two's complement, `max_coef_width` bits) |
| `B0_coef` | 5 | constant coefficient B0 (two's complement, `max_coef_width` bits) |
| `B1_coef` | -6 | constant coefficient B1 (two's complement, `max_coef_width` bits) |
| `B2_coef` | -2 | constant coefficient B2 (two's complement, `max_coef_width` bits) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low, synchronous |
| `init_n` | input | 1 | synchronous initialisation, active low |
| `enable` | input | 1 | 1: process a sample at this edge; 0: hold every register |
| `data_in` | input | `data_in_width` | input sample x[n] |
| `data_out` | output | `data_out_width` | filter output (Fo fraction bits) |
| `saturation` | output | 1 | a clamp acted (see `saturation_mode`) |

## Behaviour

- Structure, formats (library-defined): direct form II. `data_in` is an integer; coefficients carry `frac_coef_width` (Fc) fraction bits; the state w is a `feedback_width`-bit integer; `data_out` carries `frac_data_out_width` (Fo) fraction bits.
- Arithmetic (library-defined): w[n] = sat(x[n] + ⌊(A1·w[n−1] + A2·w[n−2]) / 2^Fc⌋); `data_out` = sat(⌊(B0·w[n] + B1·w[n−1] + B2·w[n−2]) · 2^Fo / 2^Fc⌋); sat clamps to the two's complement range of the width (`feedback_width`, `data_out_width`). Rounding is by floor.
- `saturation` (library-defined): 1 when a clamp acted for that sample (`saturation_mode` = 0), or at any sample since reset/init (`saturation_mode` = 1).
- `enable`, `out_reg` (library-defined): `enable` = 0 holds every register. `out_reg` = 1: `data_out` and `saturation` are registers loaded at the enabled edge; 0: combinational from the current `data_in` and state.
- Resets (library-defined): `init_n` synchronous, clears every register. `rst_n` synchronous (as the ChipWare table says).

## Implementation

- One combinational biquad (five multipliers) in the shared helper `cip_iir` between two state registers w[n−1], w[n−2]; the arithmetic is done at a width wide enough for three products, the input and the Fo shift.
- Output alignment: left shift by Fo−Fc when Fo ≥ Fc, otherwise arithmetic right shift by Fc−Fo.
- `DW_iir_sc` instantiates `cip_iir` with `rst_sync` = 1 and the coefficient parameters converted to `max_coef_width`-bit localparams, so synthesis folds the constant multiplications.

## Verification

- Spec: reference model `DW_iir_sc_ref` (over the shared `iir_ref`) in `tests/spec/filt_ref.v`: 128-bit integer arithmetic with ⌊v / 2^n⌋ as a loop of floor halvings; compared cycle by cycle by random simulation, driven by the memory family's phased hook `mem:spec` (`flow/hooks/mem.py`) for its `x_sticky` inputs, which hold for random stretches as they would in use.
- Manifest: bias `init_n` 0.995, `enable` 0.8; `x_cover`: saturation; small widths so both clamps act. Several of its coefficients are negative by default, so netlist jobs pass negative `-G` values through run_ip.py and circt-verilog (family page).
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=4, data_out_width=6, frac_data_out_width=0, feedback_width=8, max_coef_width=4, frac_coef_width=0, saturation_mode=1, out_reg=1, A1_coef=-2, A2_coef=3, B0_coef=5, B1_coef=-6, B2_coef=-2 | SIM_PASS | TIMEOUT/SIM_PASS / BOUNDED(8)/SIM_PASS | 1645 / 12565.8 um² |
| data_in_width=6, data_out_width=10, frac_data_out_width=3, feedback_width=10, max_coef_width=6, frac_coef_width=4, saturation_mode=0, out_reg=0, A1_coef=20, A2_coef=-9, B0_coef=4, B1_coef=8, B2_coef=4 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 3984 / 29433.2 um² |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| DW_iir_sc data_in_width=6, data_out_width=10, frac_data_out_width=3, feedback_width=10, max_coef_width=6, frac_coef_width=4, saturation_mode=0, out_reg=0, A1_coef=20, A2_coef=-9, B0_coef=4, B1_coef=8, B2_coef=4 | `rtl/dw/cip_iir.v` | `wire signed [AW-1:0] yal  = (ys <<< SL) >>> SR;` → `wire signed [AW-1:0] yal  = (ys <<< SL) >> SR;` | output alignment shifts in zeros (negative outputs rounded wrongly) |
| DW_iir_dc data_in_width=4, data_out_width=6, frac_data_out_width=2, feedback_width=6, max_coef_width=5, frac_coef_width=3, saturation_mode=1, out_reg=0 | `rtl/dw/cip_iir.v` | `wire signed [AW-1:0] fbs  = (a1 * sw1 + a2 * sw2) >>> FC;` → `wire signed [AW-1:0] fbs  = (a1 * sw1 + a2 * sw1) >>> FC;` | A2 weights w[n-1] instead of w[n-2] |

## Example

```verilog
DW_iir_sc #(.data_in_width(4), .data_out_width(6), .frac_data_out_width(0),
            .feedback_width(8), .max_coef_width(4), .frac_coef_width(0),
            .saturation_mode(1), .out_reg(1),
            .A1_coef(-2), .A2_coef(3), .B0_coef(5), .B1_coef(-6), .B2_coef(-2)) u0 (
  .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable),
  .data_in(data_in), .data_out(data_out), .saturation(saturation));
```
