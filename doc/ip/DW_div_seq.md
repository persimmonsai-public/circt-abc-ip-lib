# DW_div_seq — sequential (multi-cycle) divider

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_div_seq.v` (self-contained, no helpers) |
| ChipWare | [CW_div_seq](CW_div_seq.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_div_seq_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Divides `a` by `b` over several clock cycles: `quotient` is `a / b` rounded
toward zero and `remainder` takes `a`'s sign (Verilog `/` and `%`), with two's
complement operands when `tc_mode = 1`. `divide_by_0` flags `b == 0`. The
start/hold/complete handshake is the one documented in `DW_mult_seq.v`
(see [DW_mult_seq](DW_mult_seq.md)).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 3 | width of `a` and `quotient` |
| `b_width` | 3 | width of `b` and `remainder` |
| `tc_mode` | 0 | 0 = unsigned, 1 = two's complement |
| `num_cyc` | 3 | cycles per operation; legal 3 to the operand width (family page) |
| `rst_mode` | 0 | 0 = asynchronous, 1 = synchronous reset (`rst_n` active low) |
| `input_mode` | 1 | 1 = `a`/`b` registered at the start edge; 0 = read directly |
| `output_mode` | 1 | 1 = result outputs are registers; 0 = working registers drive them |
| `early_start` | 0 | 1 = first step runs in the start cycle on the live operands |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `hold` | input | 1 | 1 freezes an operation in progress |
| `start` | input | 1 | 1 at a rising edge starts a new operation |
| `a` | input | `a_width` | dividend |
| `b` | input | `b_width` | divisor |
| `complete` | output | 1 | 1 when no operation is in progress |
| `divide_by_0` | output | 1 | `b == 0` |
| `quotient` | output | `a_width` | `a / b`, rounded toward zero |
| `remainder` | output | `b_width` | remainder, sign of `a` |

## Behaviour

- Handshake (library-defined, as DW_mult_seq): `start` at an edge starts a new operation and aborts one in progress, winning over `hold`; `hold = 1` freezes an operation; `complete = 1` whenever no operation is in progress, including after reset.
- Latency with `hold` low: started at edge t, complete after edge t + num_cyc − 1 (`early_start = 0`) or t + num_cyc − 2 (`early_start = 1`).
- `input_mode = 0`: operands must be stable until `complete` (and while the result is read with `output_mode = 0`), otherwise the result is undefined.
- `output_mode = 1`: all three result outputs (`quotient`, `remainder`, `divide_by_0`) are registers loaded on completion, 0 after reset. `output_mode = 0`: valid only while `complete = 1` after an operation.
- Remainder sign: takes `a`'s sign (Verilog `%`); there is no `rem_mode` (library-defined).
- Divide by zero (library-defined, same as DW_div): `quotient` = all ones (unsigned) or saturated by `a`'s sign (`tc_mode = 1`: `01…1` for a ≥ 0, `10…0` for a < 0); `remainder` = `a`'s low `b_width` bits (sign-extended `a`).
- `rst_mode`: 0 = asynchronous, 1 = synchronous, `rst_n` active low.

## Implementation

- Restoring division of |a| by |b|, K = ceil(a_width / (num_cyc − 1)) quotient bits per step, followed by a sign fix-up of quotient and remainder.
- With `output_mode = 1` the sign fix-up is applied to the final step's result as it is loaded into the output registers.

## Verification

- Spec: `DW_div_seq_ref` in `tests/spec/dp_ref.v`, 20,000-cycle random simulation with biased `start` (0.12) / `hold` (0.25), spec hook `dp:seq_spec` (`flow/hooks/dp.py`: sticky operands for `input_mode = 0`, coverage floor of 1 completed result in 50 cycles).
- Netlist: 8-cycle bounded proof from reset plus gate-level simulation (induction does not close on `_seq` state); the 8x8/num_cyc 3 configuration hit the SAT timeout and the `sim_only` 16-bit configuration is gate-level simulation only.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, tc_mode=0, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 339 / 3160.5 um² |
| a_width=8, b_width=8, tc_mode=1, num_cyc=4, rst_mode=1, input_mode=1, output_mode=0, early_start=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 374 / 2745.1 um² |
| a_width=8, b_width=5, tc_mode=1, num_cyc=3, rst_mode=0, input_mode=0, output_mode=1, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 262 / 2198.4 um² |
| a_width=6, b_width=6, tc_mode=1, num_cyc=6, rst_mode=1, input_mode=0, output_mode=0, early_start=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 189 / 1407.6 um² |
| a_width=16, b_width=8, tc_mode=0, num_cyc=6, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 440 / 4290.4 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_div_seq.v` | hold ignored (`adv = ~start & busy`) | a_width=8, b_width=8, tc_mode=0, num_cyc=3, rst_mode=0, input_mode=1, output_mode=1, early_start=0 | caught |
| `DW_div_seq.v` | remainder takes the divisor's sign | a_width=8, b_width=5, tc_mode=1, num_cyc=3, rst_mode=0, input_mode=0, output_mode=1, early_start=0 | caught |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_div_seq_props.v` (port level, from the contract), harness `tests/formal/dp/DW_div_seq_fv.v`, settings `tests/formal/dp/DW_div_seq.formal.yaml`.
- What they check: `complete` against a ghost step counter (falls at `start`, rises exactly num_cyc − 1 − early_start un-held edges later; `hold` freezes; `start` aborts and restarts, winning over `hold`; 1 when idle and after reset); `output_mode = 1`: the three outputs are 0 after reset, change only at a completion and then hold the last result; `output_mode = 0`: the result is checked while `complete = 1` after an operation; `rst_mode = 0`: `complete = 1` (and the registered outputs 0) while `rst_n` is low; the result equals Verilog `/` and `%` on the operands captured at `start` (two's complement for tc_mode = 1, most negative / −1 wrapping), and the divide-by-0 outputs (saturated quotient, `a`'s low bits). With input_mode = 0 the stability rule is not assumed: the result is checked only while `a`/`b` kept their start-cycle values, exactly where the contract defines it.
- Configurations: the five non-wide manifest ones, {8, 8, 0, 3, 0, 1, 1, 0}, {8, 8, 1, 4, 1, 1, 0, 1}, {8, 5, 1, 3, 0, 0, 1, 0}, {6, 6, 1, 6, 1, 0, 0, 0}, and {5, 8, 1, 3, 0, 1, 1, 0} (b_width > a_width: the divide-by-zero remainder is a sign-extended) (a_width, b_width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_div_seq`): PROVEN (abc pdr, no helper invariants; the 8 × 8 signed one in 339 s) and COVERED at all four.
- Contract note: with output_mode = 0 the outputs after reset (before any operation) are not 0 (`divide_by_0` = 1 and `quotient`, `remainder` follow the live operands when input_mode = 0). The header only gives a reset value for output_mode = 1, so this is not checked; DW_mult_seq's header ("after reset … product = 0") reads as if it applied to every mode.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 5: hold ignored, remainder with the divisor's sign (`tests/controls.d/dp.yaml`); divide by 0 saturating toward the wrong sign, rst_mode = 0 reset made synchronous, early_start latency off by one (`tests/controls.d/formal_seq.yaml`) — all caught.

## Example

```verilog
DW_div_seq #(.a_width(8), .b_width(8), .tc_mode(0), .num_cyc(3), .rst_mode(0),
             .input_mode(1), .output_mode(1), .early_start(0))
  u0 (.clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .b(b),
      .complete(complete), .divide_by_0(divide_by_0),
      .quotient(quotient), .remainder(remainder));
```
