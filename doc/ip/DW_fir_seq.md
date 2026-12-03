# DW_fir_seq — sequential FIR filter, one multiply-accumulate per cycle

[Index](README.md) · [Family: Filter (FIR and IIR)](../families/filt.md)

| | |
|---|---|
| Family | filt |
| RTL | `rtl/dw/DW_fir_seq.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | [CW_fir_seq](CW_fir_seq.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fir_seq_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

An `order`-tap FIR filter that computes one tap per clock with a single multiplier and adder. A `run` request while idle (`hold` = 1) takes `data_in` into the sample delay line and captures `init_acc_val`; after `order` edges `data_out` is loaded with `init_acc_val` + Σ c[k]·x[k] and `hold` rises again. Coefficients are loaded serially as in DW_fir and should only change while `hold` = 1.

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
| `run` | input | 1 | start a computation (handshake; ignored while busy) |
| `data_in` | input | `data_in_width` | input sample |
| `coef_in` | input | `coef_width` | serial coefficient input |
| `init_acc_val` | input | `data_out_width` | initial value of the sum |
| `start` | output | 1 | 1 for one cycle after a computation starts |
| `hold` | output | 1 | 1 while idle |
| `data_out` | output | `data_out_width` | last result; holds between samples |

## Behaviour

- Coefficients (library-defined): a shift chain; `coef_shift_en` = 1 at an edge loads c[0] from `coef_in` and moves c[k−1] to c[k]. DW_fir_seq has no `coef_out` port (unlike DW_fir). The coefficient shifted in first ends in c[`order`−1] and weights the oldest sample. Change them only while `hold` = 1.
- Handshake (library-defined): `run` = 1 while idle (`hold` = 1) takes `data_in` into the sample line and `init_acc_val`, pulses `start` for one cycle and drops `hold`; one tap per edge; after `order` edges `data_out` is loaded and `hold` rises. `run` is ignored while busy.
- Sum: `init_acc_val` + Σ c[k]·x[k], x[0] the new sample, x[k] the sample taken k runs earlier; `tc` as DW_fir; mod 2^`data_out_width`; `data_out` holds between samples.
- Undefined (library-defined): the result is undefined if `tc` or the coefficients change during a computation.
- `rst_n` (library-defined, from the ChipWare table): asynchronous, active low; clears coefficients, samples and `data_out`. `hold` = 1 after reset.

## Implementation

- One `DW02_mult` and one adder; a tap counter (`$clog2(order+1)` bits, 0 = idle) selects the sample and coefficient for each cycle (tap k = `order` − counter).
- Accumulator register plus a separate `data_out` register loaded on the last tap.

## Verification

- Spec: reference model `DW_fir_seq_ref` in `tests/spec/filt_ref.v`, which computes the whole sum when its cycle count runs out and marks the result undefined if `tc` or the coefficients moved meanwhile; compared cycle by cycle by random simulation, driven by the memory family's phased hook `mem:spec` (`flow/hooks/mem.py`) for its `x_sticky` inputs, which hold for random stretches as they would in use.
- Manifest: `x_sticky` `tc` 0.003, `init_acc_val` 0.05; bias `coef_shift_en` 0.05, `run` 0.3; `x_cover`: hold, start.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, coef_width=8, data_out_width=18, order=6 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 892 / 8951.1 um² |
| data_in_width=4, coef_width=5, data_out_width=9, order=2 | SIM_PASS | TIMEOUT/SIM_PASS / BOUNDED(8)/SIM_PASS | 275 / 2497.4 um² |
| data_in_width=5, coef_width=4, data_out_width=12, order=7 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 478 / 4545.6 um² |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| data_in_width=5, coef_width=4, data_out_width=12, order=7 | `rtl/dw/DW_fir_seq.v` | `if (tap == 1) out_q <= sum[OW-1:0];` → `if (tap == 2) out_q <= sum[OW-1:0];` | result taken one tap early |

### Formal (phase 2)

- Properties: `tests/formal/filt/DW_fir_seq_props.v` (port level, from the contract), harness `tests/formal/filt/DW_fir_seq_fv.v`, settings `tests/formal/filt/DW_fir_seq.formal.yaml`.
- What they check: a ghost coefficient chain (coef_shift_en shifts coef_in into c[0]) and sample line (an accepted run shifts data_in into x[0]); `hold` = 0 exactly for the `order` cycles after an accepted run (run while idle), `run` ignored while busy; `start` = 1 exactly in the cycle after an accepted run; `data_out` = init_acc_val + Σ c[k]·x[k] (two's complement when tc = 1, mod 2^data_out_width) loaded at the last tap edge and held until the next result; asynchronous reset: `hold` = 1, `start` = 0, `data_out` = 0 while `rst_n` is low, coefficients and samples cleared. A computation during which the coefficients shift (including at the run edge, as in the spec model) or tc changes has an undefined result: it is not assumed away but recorded, and that result is not checked.
- Configurations: the three manifest ones, {4, 5, 9, 2}, {5, 4, 12, 7}, {8, 8, 18, 6} (data_in_width, coef_width, data_out_width, order).
- Helper invariants: `tests/formal/filt/DW_fir_seq_aux.v` (RTL-aware, allowed by the plan only to make the port-level properties inductive): the block's coefficient chain, sample line, tap counter and start flop equal the ghost state, and during a computation without a coefficient shift or tc change the accumulator holds init_acc_val plus the taps added so far. `flow/formal.py` wires its `dut__*` / `props__*` inputs to those internal signals.
- Result (2026-10-28): **PROVEN** (k-induction, `smtbmc bitwuzla`, k = 2), BMC PASS(16) (`smtbmc yices`) and COVERED at all three: proof of order 2 in about 1 s, order 7 in 16 s, order 6 (8 × 8) in 12–18 min; BMC of order 6 about 9 min. The BMC task is there because k-induction only searches k steps for a counterexample: on the planted bugs the proof gives UNKNOWN(induction) and the BMC the failure. The helper invariants are loaded for the proof only. Without the helper invariants, abc pdr, suprove and rIC3 did not close order 6 or 7 in 30 min, even at 2-bit data, and abc pdr took about 16 min on order 2 even with them.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 5: result taken one tap early (`tests/controls.d/filt.yaml`); start pulsing for a run while busy, coefficient chain shifting the wrong way, products never sign-extended, asynchronous reset made synchronous (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example

```verilog
DW_fir_seq #(.data_in_width(8), .coef_width(8), .data_out_width(16), .order(6)) u0 (
  .clk(clk), .rst_n(rst_n), .coef_shift_en(coef_shift_en), .tc(tc), .run(run),
  .data_in(data_in), .coef_in(coef_in), .init_acc_val(init_acc_val),
  .start(start), .hold(hold), .data_out(data_out));
```
