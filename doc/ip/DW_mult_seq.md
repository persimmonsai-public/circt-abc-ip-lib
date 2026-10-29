# DW_mult_seq — sequential (multi-cycle) multiplier

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_mult_seq.v` (self-contained, no helpers) |
| ChipWare | [CW_mult_seq](CW_mult_seq.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_mult_seq_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Computes `product = a * b` over several clock cycles, treating both operands
as two's complement when `tc_mode = 1` and as unsigned otherwise. An operation
is started with `start`, can be frozen with `hold`, and `complete` signals when
no operation is in progress. The handshake is library-defined (the public
material gives the port names only); DW_div_seq and DW_sqrt_seq reuse it exactly.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 3 | width of `a` |
| `b_width` | 3 | width of `b` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement operands |
| `num_cyc` | 3 | cycles per operation; legal 3 to the operand width (family page) |
| `rst_mode` | 0 | 0 = asynchronous reset, 1 = synchronous reset (`rst_n` active low) |
| `input_mode` | 1 | 1 = `a`/`b` registered at the start edge; 0 = read directly |
| `output_mode` | 1 | 1 = `product` is a result register; 0 = working register drives `product` |
| `early_start` | 0 | 1 = first step runs in the start cycle on the live operands |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `hold` | input | 1 | 1 freezes an operation in progress |
| `start` | input | 1 | 1 at a rising edge starts a new operation |
| `a` | input | `a_width` | multiplicand |
| `b` | input | `b_width` | multiplier |
| `complete` | output | 1 | 1 when no operation is in progress |
| `product` | output | `a_width+b_width` | `a * b` |

## Behaviour

- `start = 1` at an edge begins a new operation and aborts any operation in progress; `start` has priority over `hold` (library-defined).
- `hold = 1` freezes an operation in progress: no step at that edge (library-defined).
- Latency, with `hold` low: an operation started at edge t completes (`complete` rises, result valid) after edge t + num_cyc − 1 (`early_start = 0`) or t + num_cyc − 2 (`early_start = 1`) (library-defined).
- `complete = 1` whenever no operation is in progress, including after reset.
- `input_mode = 0`: `a`/`b` must be held stable until `complete` (and, with `output_mode = 0`, for as long as the result is read); otherwise the result is undefined (library-defined).
- `output_mode = 1`: `product` is loaded on completion and holds the last result (0 after reset) during the next operation. `output_mode = 0`: `product` is the working register, valid only while `complete = 1` after an operation (library-defined).
- `rst_mode`: 0 = asynchronous, 1 = synchronous, `rst_n` active low. After reset `complete = 1` and `product = 0`.

## Implementation

- Radix-2^K Horner recurrence: `acc <- acc * 2^K + chunk * b`, with K = ceil(a_width / (num_cyc − 1)) bits of `a` per step, most significant chunk first; that chunk is signed when `tc_mode = 1`.
- A step counter (`cnt`) counts the num_cyc − 1 steps; `complete = ~busy`.

## Verification

- Spec: `DW_mult_seq_ref` in `tests/spec/dp_ref.v` (counts cycles and computes the result with Verilog operators), random simulation of 20,000 cycles with biased `start` (0.12) / `hold` (0.25), through the spec hook `dp:seq_spec` (`flow/hooks/dp.py`): `input_mode = 0` configurations get sticky operands (change 1 cycle in 12), and a run fails if fewer than 1 in 50 cycles shows a defined, completed result.
- Netlist: induction does not close on `_seq` blocks (internal state flops cannot be paired), so non-wide configurations get an 8-cycle bounded proof from reset plus 20,000-cycle gate-level simulation; `sim_only` and SAT-timeout configurations get gate-level simulation only.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, tc_mode=0, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 282 / 2700.1 um² |
| a_width=8, b_width=8, tc_mode=1, num_cyc=5, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 281 / 2378.5 um² |
| a_width=6, b_width=9, tc_mode=1, num_cyc=4, rst_mode=0, input_mode=0, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 236 / 2072.0 um² |
| a_width=5, b_width=5, tc_mode=0, num_cyc=3, rst_mode=1, input_mode=0, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 119 / 914.6 um² |
| a_width=16, b_width=16, tc_mode=1, num_cyc=9, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 687 / 6281.0 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_mult_seq.v` | signed weight applied to the wrong chunk (`c_in == S` → `c_in == 1`) | a_width=8, b_width=8, tc_mode=1, num_cyc=5, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_mult_seq_props.v` (port level, from the contract), harness `tests/formal/dp/DW_mult_seq_fv.v`, settings `tests/formal/dp/DW_mult_seq.formal.yaml`.
- What they check: `complete` against a ghost step counter (falls at `start`, rises exactly num_cyc − 1 − early_start un-held edges later; `hold` freezes; `start` aborts and restarts, winning over `hold`; 1 when idle and after reset); `product` = 0 after reset; `output_mode = 1`: `product` changes only at a completion and holds the last result during the next operation; `output_mode = 0`: checked while `complete = 1` after an operation; `rst_mode = 0`: `complete = 1`, `product = 0` while `rst_n` is low (asynchronous reset, which simulation cannot tell from a synchronous one); `product` = a · b (two's complement for tc_mode = 1) of the operands captured at `start`. With input_mode = 0 the stability rule is not assumed: the result is checked only while `a`/`b` kept their start-cycle values, exactly where the contract defines it.
- Configurations: the four non-wide manifest ones, {8, 8, 1, 5, 1, 1, 0, 1}, {5, 5, 0, 3, 1, 0, 0, 1}, {6, 9, 1, 4, 0, 0, 1, 0}, {8, 8, 0, 3, 0, 1, 1, 0} (a_width, b_width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_mult_seq`): PROVEN (abc pdr, no helper invariants) and COVERED at all four. The 8 × 8 signed num_cyc 5 configuration takes about 17 minutes (timeout 1800 s); the others under a minute.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 5: signed weight on the wrong chunk (`tests/controls.d/dp.yaml`); rst_mode = 0 reset made synchronous, output_mode = 1 register loaded at every step, hold ignored, b never sign-extended (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example

```verilog
DW_mult_seq #(.a_width(8), .b_width(8), .tc_mode(0), .num_cyc(3), .rst_mode(0),
              .input_mode(1), .output_mode(1), .early_start(0))
  u0 (.clk(clk), .rst_n(rst_n), .hold(hold), .start(start),
      .a(a), .b(b), .complete(complete), .product(product));
```
