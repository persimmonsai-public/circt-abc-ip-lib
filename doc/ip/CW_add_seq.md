# CW_add_seq — multi-cycle (sequential) unsigned adder with start/hold/complete handshake

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_add_seq.v`, `rtl/dw/cip_addsub_seq.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_add_seq.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-28 |

## Function
Computes `sum = a + b`, unsigned, modulo 2^a_width, over num_cyc − 1 clocked steps,
using the same start/hold/complete handshake as DW_mult_seq (input_mode, output_mode,
early_start). `b` is zero-extended or truncated to a_width bits. It is a ChipWare-only
interface with no DesignWare equivalent; the ChipWare table defines the ports, and every
behaviour after the port list is library-defined (family page).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 3 | width of `a` and of `sum` |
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
| `sum` | output | `a_width` | a + b mod 2^a_width |

## Behaviour
- `sum` = a + b, unsigned, mod 2^a_width; `b` zero-extended or truncated to a_width bits (library-defined).
- `start = 1` at an edge starts a new operation and aborts one in progress; it wins over `hold` (library-defined, the `_seq` handshake).
- `hold = 1` freezes an operation in progress: no step that edge (library-defined).
- Latency: with `hold` low, an operation started at edge t completes (`complete` rises, result valid) after edge t + num_cyc − 1 (early_start = 0) or t + num_cyc − 2 (early_start = 1, whose first step runs in the start cycle on the live operands) (library-defined).
- `complete` is 1 whenever no operation is in progress, including after reset (library-defined).
- input_mode = 1: `a`/`b` registered at the start edge. input_mode = 0: `a`/`b` are read directly and must be stable until `complete` (and while the result is read with output_mode = 0); otherwise the result is undefined (library-defined).
- output_mode = 1: the result output is a register, loaded on completion, holding the last result (0 after reset) during the next operation. output_mode = 0: the working register drives the output; valid only while `complete = 1` after an operation (library-defined).
- rst_mode: 0 = asynchronous, 1 = synchronous; `rst_n` active low. Reset clears all registers (operands, accumulator, result, carry, counter).
- Legal num_cyc: the family page gives 3 to the operand width for the `_seq` blocks.
- No carry/borrow output (the interface has none).

## Implementation
- `CW_add_seq` is a thin native wrapper over the internal helper `cip_addsub_seq` with sub = 0.
- `cip_addsub_seq`: K = ceil(a_width / (num_cyc − 1)) bits per step, least significant chunk first, with a carry register between steps.
- A down-counter of remaining steps; `complete = ~busy`.

## Verification
- Spec: `CW_add_seq_ref` in `tests/spec/dp_ref.v` (via `dp_addsub_seq_ref`: counts cycles, then computes the result with Verilog `+`), random simulation of 20,000 cycles with biased `start`/`hold` (manifest `bias: {start: 0.12, hold: 0.25}`).
- Spec hook `dp:seq_spec` (`flow/hooks/dp.py`): input_mode = 0 configurations get sticky operands (they change 1 cycle in 12), and a run in which fewer than 1 in 50 cycles shows a defined, completed result fails.
- Not yet through `flow/regress.py` or `flow/controls.py`; listed under "Added since that run" on the family page (elaborates in Icarus, Verilator and circt-verilog).

Manifest configurations (`tests/manifest.d/dp.yaml`), regressed 2026-10-28:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 112 / 1476.4 um² |
| a_width=9, b_width=5, num_cyc=4, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 109 / 1056.0 um² |
| a_width=6, b_width=10, num_cyc=6, rst_mode=0, input_mode=0, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 69 / 790.8 um² |
| a_width=7, b_width=7, num_cyc=5, rst_mode=1, input_mode=0, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 63 / 574.3 um² |
| a_width=32, b_width=32, num_cyc=5, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 415 / 5363.9 um² |

- Planted bug (`tests/controls.d/dp.yaml`, file `cip_addsub_seq.v`): "carry between chunks dropped" (`: (adv ? csum[K] : cy);` → `: (adv ? 1'b0 : cy);`), run at a_width=9, b_width=5, num_cyc=4, rst_mode=1, input_mode=1, output_mode=0, early_start=1. Not yet run.
- The other `cip_addsub_seq.v` control (targeting CW_sub_seq) mutates the same helper.

### Formal (phase 2)

- Properties: `tests/formal/dp/CW_add_seq_props.v` (port level, from the contract), harness `tests/formal/dp/CW_add_seq_fv.v`, settings `tests/formal/dp/CW_add_seq.formal.yaml`.
- What they check: the `_seq` handshake (`complete` against a ghost step counter: falls at `start`, rises num_cyc − 1 − early_start un-held edges later, `hold` freezes, `start` aborts and wins over `hold`, 1 when idle and after reset); `sum` = 0 after reset; `output_mode = 1`: `sum` changes only at a completion and holds the last result; `output_mode = 0`: checked while `complete = 1` after an operation; `rst_mode = 0`: `complete = 1`, `sum = 0` while `rst_n` is low; `sum` = a + b mod 2^a_width (b zero-extended or truncated) of the operands captured at `start`. With input_mode = 0 the result is checked only while `a`/`b` kept their start-cycle values (the stability rule is not assumed).
- Configurations: the four manifest ones up to 9 bits, {8, 8, 3, 0, 1, 1, 0}, {9, 5, 4, 1, 1, 0, 1}, {6, 10, 6, 0, 0, 1, 0}, {7, 7, 5, 1, 0, 0, 1} (a_width, b_width, num_cyc, rst_mode, input_mode, output_mode, early_start). The 32-bit configuration {32, 32, 5, 0, 1, 1, 0} did not prove in 900 s; it passes BMC to depth 12 (reset and two complete operations).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py CW_add_seq`): PROVEN (abc pdr, no helper invariants, about 1 s each) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: carry between chunks dropped (`tests/controls.d/dp.yaml`); b sign-extended instead of zero-extended, rst_mode = 0 reset made synchronous (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example
```verilog
CW_add_seq #(.a_width(8), .b_width(8), .num_cyc(3), .rst_mode(0),
  .input_mode(1), .output_mode(1), .early_start(0)) u0 (
  .clk(clk), .rst_n(rst_n), .hold(hold), .start(start),
  .a(a), .b(b), .complete(complete), .sum(sum));
```
