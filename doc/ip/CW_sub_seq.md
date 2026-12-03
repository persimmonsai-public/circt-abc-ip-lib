# CW_sub_seq — multi-cycle (sequential) unsigned subtractor with start/hold/complete handshake

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_sub_seq.v`, `rtl/dw/cip_addsub_seq.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_sub_seq.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-28 |

## Function
Computes `diff = a − b`, unsigned, modulo 2^a_width, over num_cyc − 1 clocked steps,
using the same start/hold/complete handshake as DW_mult_seq (input_mode, output_mode,
early_start). `b` is zero-extended or truncated to a_width bits. It is a ChipWare-only
interface with no DesignWare equivalent; the ChipWare table defines the ports, and every
behaviour after the port list is library-defined (family page).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 3 | width of `a` and of `diff` |
| `b_width` | 3 | width of `b` (zero-extended or truncated to a_width) |
| `num_cyc` | 3 | cycles per operation; num_cyc − 1 steps |
| `rst_mode` | 0 | 0 = asynchronous, 1 = synchronous reset |
| `input_mode` | 1 | 1 = operands registered at start, 0 = read directly |
| `output_mode` | 1 | 1 = registered result, 0 = working register drives the output |
| `early_start` | 0 | 1 = first step runs in the start cycle (one cycle less latency) |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock, rising edge |
| `rst_n` | input | 1 | reset, active low |
| `hold` | input | 1 | 1 freezes an operation in progress |
| `start` | input | 1 | 1 starts a new operation |
| `a` | input | `a_width` | operand a |
| `b` | input | `b_width` | operand b |
| `complete` | output | 1 | 1 when no operation is in progress |
| `diff` | output | `a_width` | a − b mod 2^a_width |

## Behaviour
- `diff` = a − b, unsigned, mod 2^a_width; `b` zero-extended or truncated to a_width bits (library-defined).
- `start = 1` at an edge starts a new operation and aborts one in progress; it wins over `hold` (library-defined, the `_seq` handshake).
- `hold = 1` freezes an operation in progress: no step that edge (library-defined).
- Latency: with `hold` low, an operation started at edge t completes (`complete` rises, result valid) after edge t + num_cyc − 1 (early_start = 0) or t + num_cyc − 2 (early_start = 1, whose first step runs in the start cycle on the live operands) (library-defined).
- `complete` is 1 whenever no operation is in progress, including after reset (library-defined).
- input_mode = 1: `a`/`b` registered at the start edge. input_mode = 0: `a`/`b` are read directly and must be stable until `complete` (and while the result is read with output_mode = 0); otherwise the result is undefined (library-defined).
- output_mode = 1: the result output is a register, loaded on completion, holding the last result (0 after reset) during the next operation. output_mode = 0: the working register drives the output; valid only while `complete = 1` after an operation (library-defined).
- rst_mode: 0 = asynchronous, 1 = synchronous; `rst_n` active low. Reset clears all registers (operands, accumulator, result, carry, counter).
- Legal num_cyc: the family page gives 3 to the operand width for the `_seq` blocks.
- No carry/borrow output (the interface has none).
- Subtraction is a + ~b + 1: the carry register starts at 1.

## Implementation
- `CW_sub_seq` is a thin native wrapper over the internal helper `cip_addsub_seq` with sub = 1.
- `cip_addsub_seq`: K = ceil(a_width / (num_cyc − 1)) bits per step, least significant chunk first, with a carry register between steps (for subtraction: a + ~b + 1, carry starting at 1).
- A down-counter of remaining steps; `complete = ~busy`.

## Verification
- Spec: `CW_sub_seq_ref` in `tests/spec/dp_ref.v` (via `dp_addsub_seq_ref`: counts cycles, then computes the result with Verilog `-`), random simulation of 20,000 cycles with biased `start`/`hold` (manifest `bias: {start: 0.12, hold: 0.25}`).
- Spec hook `dp:seq_spec` (`flow/hooks/dp.py`): input_mode = 0 configurations get sticky operands (they change 1 cycle in 12), and a run in which fewer than 1 in 50 cycles shows a defined, completed result fails.
- Not yet through `flow/regress.py` or `flow/controls.py`; listed under "Added since that run" on the family page (elaborates in Icarus, Verilator and circt-verilog).

Manifest configurations (`tests/manifest.d/dp.yaml`), regressed 2026-10-28:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 134 / 1492.7 um² |
| a_width=9, b_width=5, num_cyc=4, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 108 / 1041.0 um² |
| a_width=6, b_width=10, num_cyc=6, rst_mode=0, input_mode=0, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 76 / 795.8 um² |
| a_width=16, b_width=12, num_cyc=7, rst_mode=1, input_mode=1, output_mode=1, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 244 / 2406.1 um² |

- Planted bug (`tests/controls.d/dp.yaml`, file `cip_addsub_seq.v`): "subtraction misses the +1 of the two's complement (early_start only)" (`cy_in  = start ? SUB : cy;` → `cy_in  = start ? 1'b0 : cy;`), run at a_width=8, b_width=8, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0. Not yet run. Note: in `cip_addsub_seq.v` the mutated `cy_in` is only used at a start edge, and a start-edge step is only kept when early_start = 1 (with early_start = 0 the carry is loaded directly from `SUB`), so at this early_start = 0 configuration the mutant appears to be functionally identical to the RTL and may not be caught; this has not been checked by running `flow/controls.py`.
- The other `cip_addsub_seq.v` control (targeting CW_add_seq) mutates the same helper.

### Formal (phase 2)

- Properties: `tests/formal/dp/CW_sub_seq_props.v` (port level, from the contract), harness `tests/formal/dp/CW_sub_seq_fv.v`, settings `tests/formal/dp/CW_sub_seq.formal.yaml`.
- What they check: the `_seq` handshake (`complete` against a ghost step counter: falls at `start`, rises num_cyc − 1 − early_start un-held edges later, `hold` freezes, `start` aborts and wins over `hold`, 1 when idle and after reset); `diff` = 0 after reset; `output_mode = 1`: `diff` changes only at a completion and holds the last result; `output_mode = 0`: checked while `complete = 1` after an operation; `rst_mode = 0`: `complete = 1`, `diff = 0` while `rst_n` is low; `diff` = a − b mod 2^a_width (b zero-extended or truncated) of the operands captured at `start`. With input_mode = 0 the result is checked only while `a`/`b` kept their start-cycle values (the stability rule is not assumed).
- Configurations: all four manifest ones, {8, 8, 3, 0, 1, 1, 0}, {9, 5, 4, 1, 1, 0, 1}, {6, 10, 6, 0, 0, 1, 0}, {16, 12, 7, 1, 1, 1, 1} (a_width, b_width, num_cyc, rst_mode, input_mode, output_mode, early_start).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py CW_sub_seq`): PROVEN (abc pdr, no helper invariants) and COVERED at all four. The 16 × 12 configuration takes 36–43 minutes (timeout 4500 s); the others about 1 s.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: the missing +1 of the two's complement with early_start (`tests/controls.d/dp.yaml`); hold ignored, output_mode = 1 register loaded at every step (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example
```verilog
CW_sub_seq #(.a_width(8), .b_width(8), .num_cyc(3), .rst_mode(0),
  .input_mode(1), .output_mode(1), .early_start(0)) u0 (
  .clk(clk), .rst_n(rst_n), .hold(hold), .start(start),
  .a(a), .b(b), .complete(complete), .diff(diff));
```
