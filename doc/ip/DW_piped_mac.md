# DW_piped_mac — pipelined multiply-accumulate with pipeline management

[Index](README.md) · [Family: Low-power (pipeline management)](../families/lp.md)

| | |
|---|---|
| Family | lp |
| RTL | `rtl/dw/DW_piped_mac.v`, `rtl/dw/cip_lp_pipe.v`, `rtl/dw/DW_pl_reg.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_piped_mac_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

An operation launched with `launch` = 1 carries `a`, `b`, `clr_acc_n` and `launch_id`. It passes through N pipeline registers, N = number of 1 bits in `pipe_reg`, and is then accumulated: `acc <= (clr_acc_n ? acc : 0) + a*b`, with `clr_acc_n` as launched. The accumulator is the last of the N+1 stages, managed as DW_lp_pipe_mgr (launch/accept_n flow control, `arrive`/`arrive_id`, `pipe_full`/`pipe_ovf`/`pipe_census`).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of `a` |
| `b_width` | 8 | width of `b` |
| `acc_width` | 16 | width of the accumulator `acc` |
| `tc` | 0 | 1: `a`·`b` two's complement (sign-extended); 0: unsigned |
| `pipe_reg` | 0 | 3-bit mask; popcount (0–3) = number of pipeline registers before the accumulator; which bit is set makes no functional difference |
| `id_width` | 1 | width of `launch_id` / `arrive_id` |
| `no_pm` | 0 | 1: no flow control (`accept_n` ignored) |
| `op_iso_mode` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low, asynchronous; empties the pipeline and clears `acc` |
| `init_n` | input | 1 | synchronous initialisation, active low; empties the pipeline and clears `acc` |
| `clr_acc_n` | input | 1 | 0: this operation starts from 0 instead of `acc` (sampled with `launch`) |
| `a` | input | `a_width` | multiplicand |
| `b` | input | `b_width` | multiplier |
| `acc` | output | `acc_width` | accumulator |
| `launch` | input | 1 | start an operation |
| `launch_id` | input | `id_width` | ID carried with the operation |
| `pipe_full` | output | 1 | a launch could not be taken now |
| `pipe_ovf` | output | 1 | launch while full (dropped) |
| `accept_n` | input | 1 | downstream accepts the result, active low |
| `arrive` | output | 1 | `acc` holds a result not yet pushed |
| `arrive_id` | output | `id_width` | `launch_id` of that result |
| `push_out_n` | output | 1 | 0 when the result is pushed |
| `pipe_census` | output | 3 | stages holding data, zero-extended to 3 bits |

## Behaviour

- Accumulation (library-defined): `acc ← (clr_acc_n ? acc : 0) + a·b` when an operation enters the accumulator stage. `clr_acc_n` travels with the operation (sampled with `launch`). `tc` = 1: `a·b` two's complement, sign-extended; sum mod 2^`acc_width`. `acc` holds between operations.
- `pipe_reg` (library-defined): the number of 1 bits (0–3) is the number of pipeline registers before the accumulator; which bit is set makes no functional difference.
- Flow control (library-defined): as DW_lp_pipe_mgr with `popcount(pipe_reg) + 1` stages, the accumulator being the output stage; `pipe_census` zero-extended to 3 bits. While the result is not accepted, operations behind it wait.
- `no_pm` = 1 (library-defined): `accept_n` is ignored (read as 0); every result is pushed as it arrives, the pipeline never stalls, `pipe_full` = `pipe_ovf` = 0.
- Resets (library-defined): `rst_n` asynchronous, `init_n` synchronous, both active low; both empty the pipeline and clear `acc`.
- `op_iso_mode`: accepted and ignored (library-defined).

## Implementation

- `cip_lp_pipe` with S = N + 1 stages (asynchronous reset) generates the enables; `accept_n & (no_pm == 0)` is its accept input.
- A `DW_pl_reg` driven by `en[N-1:0]` carries `{clr_acc_n, a, b}` through the N operand registers (N = 0: wires).
- `DW02_mult` and the adder sit in front of the `acc` register, which loads on `en[N]`. circt-abc's default flow does not retime ([retiming](../retiming.md)), so `pipe_reg` only sets latency; the whole multiply-add is in front of `acc`.

## Verification

- Spec: random simulation, cycle by cycle, against the reference model `DW_piped_mac_ref` in `tests/spec/lp_ref.v` (the default sequential check: no `spec_hook`; procedural backward scans over per-stage arrays, written differently from the RTL). The model carries the operands through the stages and multiplies with Verilog operators when they reach the accumulator; `no_pm` = 1 reads `accept_n` as 0.
- Manifest stimulus bias: `init_n` 0.99, `clr_acc_n` 0.8, `launch` 0.6, `accept_n` 0.35. Configurations cover every `pipe_reg` population count and `no_pm`.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=8, b_width=8, acc_width=16, tc=0, pipe_reg=0, id_width=1, no_pm=0, op_iso_mode=0 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 526 / 3878.7 um² |
| a_width=6, b_width=5, acc_width=14, tc=1, pipe_reg=3, id_width=2, no_pm=0, op_iso_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 352 / 3321.9 um² |
| a_width=4, b_width=7, acc_width=11, tc=1, pipe_reg=7, id_width=3, no_pm=0, op_iso_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 400 / 3983.8 um² |
| a_width=5, b_width=5, acc_width=12, tc=0, pipe_reg=4, id_width=2, no_pm=1, op_iso_mode=0 | SIM_PASS | PASS / PASS | 262 / 2274.7 um² |
| a_width=16, b_width=16, acc_width=40, tc=1, pipe_reg=2, id_width=4, no_pm=0, op_iso_mode=0 (`sim_only`) | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 2271 / 16862.4 um² |

Planted bugs (controls) touching this block or the helpers it uses (rows naming another block run on that block, not on this one):

| control config | file | mutation | what |
|---|---|---|---|
| a_width=6, b_width=5, acc_width=14, tc=1, pipe_reg=3, id_width=2, no_pm=0 | `rtl/dw/DW_piped_mac.v` | `wire [acc_width-1:0] base = op[W-1] ? acc_q` → `wire [acc_width-1:0] base = clr_acc_n ? acc_q` | clr_acc_n taken at the accumulator instead of with the launch |
| a_width=5, b_width=5, acc_width=12, tc=0, pipe_reg=4, id_width=2, no_pm=1 | `rtl/dw/DW_piped_mac.v` | `.accept_n(accept_n & (no_pm == 0))` → `.accept_n(accept_n)` | no_pm = 1 still stalls on accept_n |
| DW_lp_pipe_mgr stages=4, id_width=3 | `rtl/dw/cip_lp_pipe.v` | `assign leave[i] = v[i] & can[i+1];` → `assign leave[i] = v[i] & ~v[i+1];` | no bubble collapsing behind a draining stage |
| DW_lp_piped_div a_width=8, b_width=4, id_width=2, in_reg=1, stages=2, out_reg=0, tc_mode=1, rst_mode=1, rem_mode=0 | `rtl/dw/cip_lp_pipe.v` | `assign arrive_id   = id[(stages-1)*id_width +: id_width];` → `assign arrive_id   = id[id_width-1:0];` | arrive_id taken from the first stage |
| DW_lp_piped_prod_sum a_width=5, b_width=6, num_inputs=2, sum_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1 | `rtl/dw/cip_lp_pipe.v` | `assign can[i]         = ~v[i] \| leave[i];` → `assign can[i]         = ~v[i];` | a full stage cannot load while its data leaves (throughput halved, ids/data still in order) |
| DW_pl_reg width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 | `rtl/dw/DW_pl_reg.v` | `assign nx[i*width +: width] = enable[i] ?` → `assign nx[i*width +: width] = enable[0] ?` | every stage loads on enable[0] |

### Formal (phase 2)

- Properties: `tests/formal/lp/DW_piped_mac_props.v` (port level, from the contract), harness `tests/formal/lp/DW_piped_mac_fv.v`, settings `tests/formal/lp/DW_piped_mac.formal.yaml`.
- What they check: ghost valid bit per stage rebuilt from `launch`/`accept_n` by the documented stage-movement rule, against `arrive`, `push_out_n`, `pipe_census`, `pipe_full` and `pipe_ovf` (combinational, also while an asynchronous `rst_n` is low), with `popcount(pipe_reg) + 1` stages and the census zero-extended to 3 bits; no_pm = 1: never full, no overflow, every arrival pushed; no loss and order: one arbitrary accepted launch is tracked; it stays inside behind exactly the launches accepted before it, reaches the output only after they have been pushed, and arrives there with its `launch_id` (a, b and clr_acc_n of the tracked launch are kept); bounded latency: while `accept_n` stays 0 it reaches the output stage one stage per cycle; accumulation: when the tracked operation enters the accumulator, `acc` becomes `(clr_acc_n ? acc : 0) + a·b` with the launched operands (tc = 1: signed, sign-extended; mod 2^acc_width) and holds while it waits; `acc` holds at every edge where nothing enters the accumulator; `rst_n` (asynchronous) and `init_n` clear `acc`.
- Configurations: {6, 6, 13, 0, 0, 1, 0, 0}, {6, 5, 14, 1, 3, 2, 0, 0}, {4, 7, 11, 1, 7, 3, 0, 0}, {5, 5, 12, 0, 4, 2, 1, 0}, {3, 3, 6, 1, 0, 1, 1, 1}, {3, 4, 6, 1, 2, 2, 0, 0} (a_width, b_width, acc_width, tc, pipe_reg, id_width, no_pm, op_iso_mode): every pipe_reg popcount 0–3, no_pm 0 and 1, an accumulator narrower than the product. The 8 × 8 / 16 manifest configuration {8, 8, 16, 0, 0, 1, 0, 0} is proven by k-induction (`smtbmc yices`, k = 4; a per-configuration engine): abc pdr did not close its accumulation check (a multiplier equivalence) within 600 s, and k-induction does not close the pipelined configurations, where a stall can last any length. The 6 × 6 / 13 configuration of the same class is proven with abc pdr.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_piped_mac --out results/formal_lp`): PROVEN (abc pdr, no helper invariants) and COVERED at all six.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 6: clr_acc_n taken at the accumulator, no_pm = 1 still stalling (`tests/controls.d/lp.yaml`); signed product zero-extended, accumulator loading on the stage-0 enable, init_n not clearing acc, acc reset made synchronous (`tests/controls.d/formal_lp.yaml`) — all caught.

## Example

```verilog
DW_piped_mac #(.a_width(8), .b_width(8), .acc_width(16), .tc(0), .pipe_reg(0),
               .id_width(1), .no_pm(0), .op_iso_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .init_n(init_n), .clr_acc_n(clr_acc_n),
  .a(a), .b(b), .acc(acc),
  .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
  .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
  .push_out_n(push_out_n), .pipe_census(pipe_census));
```
