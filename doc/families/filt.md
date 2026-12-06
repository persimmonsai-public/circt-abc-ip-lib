# Filter family: FIR and IIR filters

Files: `rtl/dw/` (`cip_iir.v` is the shared biquad), ChipWare wrappers
from `rtl/cw/tables/filt.py`. Checks: `tests/spec/filt_ref.v` (reference
models), `tests/manifest.d/filt.yaml`, `tests/controls.d/filt.yaml`. The
spec checks use the memory family's phased hook (`flow/hooks/mem.py`) for
its `x_sticky` inputs: `tc`, `init_acc_val` and the dynamic coefficients
hold for random stretches, as they would in use.

## Interface sources

Every DesignWare name below was confirmed from its public instantiation
template, `https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`.
Port descriptions and the ChipWare names come from the chisel-chipware
tables (`chipware/src/CW_<name>.scala`, Apache-2.0): for example
"coef_shift_en: enable coef_shift loading at coef_in", "run: handshake
signal that initiates the processing of data sample", "coefficients: two's
complement", "rst_n of CW_iir_sc: synchronous reset". Everything else is
this library's.

| block | template | ChipWare |
|---|---|---|
| DW_fir | `DW_fir_inst.v` | CW_fir (wrapper) |
| DW_fir_seq | `DW_fir_seq_inst.v` | CW_fir_seq (wrapper) |
| DW_iir_dc | `DW_iir_dc_inst.v` | CW_iir_dc (wrapper) |
| DW_iir_sc | `DW_iir_sc_inst.v` | CW_iir_sc (wrapper) |

## Architecture notes

- **DW_fir** is a direct form: one DW02_mult per tap and a chain of
  adders in front of the output register. circt-abc does not retime by default, so
  a transposed form would give no speed benefit here.
- **DW_fir_seq** has one DW02_mult and one adder; a tap counter selects
  the sample and coefficient for each cycle.
- **DW_iir_dc / DW_iir_sc** are one combinational biquad (five
  multipliers) between two state registers; DW_iir_sc ties the
  coefficient inputs to its parameters and lets synthesis fold them.

## Library-defined behaviour

| block | where the public material is silent | this library |
|---|---|---|
| DW_fir, DW_fir_seq | coefficients | a shift chain: coef_shift_en = 1 at an edge loads c[0] from coef_in and moves c[k−1] to c[k]; DW_fir's coef_out = c[order−1] (DW_fir_seq has no coef_out). The coefficient shifted in first ends in c[order−1] and weights the oldest sample |
| DW_fir | filtering | at every edge data_out ← init_acc_val + Σ c[k]·x[k], x[0] = data_in now, x[k] = data_in k edges ago, with the coefficients before that edge's shift. tc = 1: two's complement data and coefficients; sum mod 2^data_out_width |
| DW_fir_seq | handshake | run = 1 while idle (hold = 1) takes data_in into the sample line and init_acc_val, pulses start for one cycle and drops hold; one tap per edge; after `order` edges data_out is loaded and hold rises. run is ignored while busy. The result is undefined if tc or the coefficients change during a computation, including a coefficient shift at the edge where run is taken (the reference model and the formal properties treat that edge as part of the computation) |
| DW_fir, DW_fir_seq | rst_n | asynchronous (the ChipWare table); clears coefficients, samples and data_out |
| DW_iir_\* | structure, formats | direct form II. data_in is an integer; coefficients carry frac_coef_width fraction bits; the state w is a feedback_width-bit integer; data_out carries frac_data_out_width fraction bits |
| DW_iir_\* | arithmetic | w[n] = sat(x[n] + ⌊(A1·w[n−1] + A2·w[n−2]) / 2^Fc⌋); data_out = sat(⌊(B0·w[n] + B1·w[n−1] + B2·w[n−2]) · 2^Fo / 2^Fc⌋); sat clamps to the two's complement range of the width (feedback_width, data_out_width) |
| DW_iir_\* | saturation | 1 when a clamp acted for that sample (saturation_mode = 0), or at any sample since reset/init (saturation_mode = 1) |
| DW_iir_\* | enable, out_reg | enable = 0 holds every register. out_reg = 1: data_out and saturation are registers loaded at the enabled edge; 0: combinational from the current data_in and state |
| DW_iir_\* | resets | init_n synchronous, clears every register. rst_n asynchronous for DW_iir_dc, synchronous for DW_iir_sc (as the ChipWare tables say) |

## Verification

Regressed 2026-10-28 (results on each block's page). `filt_ref.v` keeps samples and coefficients in arrays
and sums in wide signed integers; DW_fir_seq's model computes its whole
sum when its cycle count runs out (and marks the result undefined if tc or
the coefficients moved meanwhile); the biquad model works in 128-bit
integers with ⌊v / 2^n⌋ as a loop of floor halvings. Configurations
include order 2 and 9, unsigned and signed, every out_reg /
saturation_mode combination, Fo above and below Fc, and widths small
enough that both clamps act (`x_cover: saturation`). The widest
configurations of DW_fir and DW_iir_dc are `sim_only`. 5 planted bugs.
Everything elaborates cleanly in Icarus, Verilator and circt-verilog.

Note: three of DW_iir_sc's default coefficients are negative, so its netlist
jobs pass negative `-G` values through run_ip.py and circt-verilog, which
no earlier block did.
