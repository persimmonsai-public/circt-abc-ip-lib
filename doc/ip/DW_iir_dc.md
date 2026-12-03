# DW_iir_dc — second-order IIR filter with dynamic (port) coefficients

[Index](README.md) · [Family: Filter (FIR and IIR)](../families/filt.md)

| | |
|---|---|
| Family | filt |
| RTL | `rtl/dw/DW_iir_dc.v`, `rtl/dw/cip_iir.v` |
| ChipWare | [CW_iir_dc](CW_iir_dc.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_iir_dc_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

A biquad (second-order) IIR filter in direct form II whose five coefficients A1, A2, B0, B1, B2 are input ports. Each enabled sample updates the feedback state w and produces `data_out` with `frac_data_out_width` fraction bits; intermediate and output values are clamped to their widths and `saturation` reports when a clamp acted. Behaviour is that of the shared helper `cip_iir` with an asynchronous `rst_n`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 8 | width of `data_in` (two's complement integer) |
| `data_out_width` | 16 | width of `data_out` |
| `frac_data_out_width` | 4 | Fo: fraction bits of `data_out` |
| `feedback_width` | 12 | width of the state w (two's complement integer) |
| `max_coef_width` | 8 | coefficient width |
| `frac_coef_width` | 4 | Fc: fraction bits of the coefficients |
| `saturation_mode` | 0 | 0: `saturation` per sample; 1: sticky since reset/init |
| `out_reg` | 1 | 1: registered `data_out`/`saturation`; 0: combinational |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low, asynchronous |
| `init_n` | input | 1 | synchronous initialisation, active low |
| `enable` | input | 1 | 1: process a sample at this edge; 0: hold every register |
| `A1_coef` | input | `max_coef_width` | coefficient A1 (two's complement, Fc fraction bits) |
| `A2_coef` | input | `max_coef_width` | coefficient A2 (two's complement, Fc fraction bits) |
| `B0_coef` | input | `max_coef_width` | coefficient B0 (two's complement, Fc fraction bits) |
| `B1_coef` | input | `max_coef_width` | coefficient B1 (two's complement, Fc fraction bits) |
| `B2_coef` | input | `max_coef_width` | coefficient B2 (two's complement, Fc fraction bits) |
| `data_in` | input | `data_in_width` | input sample x[n] |
| `data_out` | output | `data_out_width` | filter output (Fo fraction bits) |
| `saturation` | output | 1 | a clamp acted (see `saturation_mode`) |

## Behaviour

- Structure, formats (library-defined): direct form II. `data_in` is an integer; coefficients carry `frac_coef_width` (Fc) fraction bits; the state w is a `feedback_width`-bit integer; `data_out` carries `frac_data_out_width` (Fo) fraction bits.
- Arithmetic (library-defined): w[n] = sat(x[n] + ⌊(A1·w[n−1] + A2·w[n−2]) / 2^Fc⌋); `data_out` = sat(⌊(B0·w[n] + B1·w[n−1] + B2·w[n−2]) · 2^Fo / 2^Fc⌋); sat clamps to the two's complement range of the width (`feedback_width`, `data_out_width`). Rounding is by floor.
- `saturation` (library-defined): 1 when a clamp acted for that sample (`saturation_mode` = 0), or at any sample since reset/init (`saturation_mode` = 1).
- `enable`, `out_reg` (library-defined): `enable` = 0 holds every register. `out_reg` = 1: `data_out` and `saturation` are registers loaded at the enabled edge; 0: combinational from the current `data_in` and state.
- Resets (library-defined): `init_n` synchronous, clears every register. `rst_n` asynchronous (as the ChipWare table says).

## Implementation

- One combinational biquad (five multipliers) in the shared helper `cip_iir` between two state registers w[n−1], w[n−2]; the arithmetic is done at a width wide enough for three products, the input and the Fo shift.
- Output alignment: left shift by Fo−Fc when Fo ≥ Fc, otherwise arithmetic right shift by Fc−Fo.
- `DW_iir_dc` instantiates `cip_iir` with `rst_sync` = 0.

## Verification

- Spec: reference model `DW_iir_dc_ref` (over the shared `iir_ref`) in `tests/spec/filt_ref.v`: 128-bit integer arithmetic with ⌊v / 2^n⌋ as a loop of floor halvings; compared cycle by cycle by random simulation, driven by the memory family's phased hook `mem:spec` (`flow/hooks/mem.py`) for its `x_sticky` inputs, which hold for random stretches as they would in use.
- Manifest: bias `init_n` 0.995, `enable` 0.8; `x_cover`: saturation; small widths so both clamps act. The coefficient ports are `x_sticky` (0.003 each).
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, data_out_width=16, frac_data_out_width=4, feedback_width=12, max_coef_width=8, frac_coef_width=4, saturation_mode=0, out_reg=1 (`sim_only`) | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 6068 / 45264.7 um² |
| data_in_width=4, data_out_width=6, frac_data_out_width=2, feedback_width=6, max_coef_width=5, frac_coef_width=3, saturation_mode=1, out_reg=0 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 946 / 7159.4 um² |
| data_in_width=6, data_out_width=8, frac_data_out_width=0, feedback_width=9, max_coef_width=4, frac_coef_width=2, saturation_mode=0, out_reg=0 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 2142 / 16340.7 um² |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| DW_iir_dc data_in_width=4, data_out_width=6, frac_data_out_width=2, feedback_width=6, max_coef_width=5, frac_coef_width=3, saturation_mode=1, out_reg=0 | `rtl/dw/cip_iir.v` | `wire signed [AW-1:0] fbs  = (a1 * sw1 + a2 * sw2) >>> FC;` → `wire signed [AW-1:0] fbs  = (a1 * sw1 + a2 * sw1) >>> FC;` | A2 weights w[n-1] instead of w[n-2] |
| DW_iir_sc data_in_width=6, data_out_width=10, frac_data_out_width=3, feedback_width=10, max_coef_width=6, frac_coef_width=4, saturation_mode=0, out_reg=0, A1_coef=20, A2_coef=-9, B0_coef=4, B1_coef=8, B2_coef=4 | `rtl/dw/cip_iir.v` | `wire signed [AW-1:0] yal  = (ys <<< SL) >>> SR;` → `wire signed [AW-1:0] yal  = (ys <<< SL) >> SR;` | output alignment shifts in zeros (negative outputs rounded wrongly) |

## Example

```verilog
DW_iir_dc #(.data_in_width(8), .data_out_width(16), .frac_data_out_width(4),
            .feedback_width(12), .max_coef_width(8), .frac_coef_width(4),
            .saturation_mode(0), .out_reg(1)) u0 (
  .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable),
  .A1_coef(a1), .A2_coef(a2), .B0_coef(b0), .B1_coef(b1), .B2_coef(b2),
  .data_in(data_in), .data_out(data_out), .saturation(saturation));
```
