# DW_lp_piped_prod_sum — managed pipelined sum of products

[Index](README.md) · [Family: Low-power (pipeline management)](../families/lp.md)

| | |
|---|---|
| Family | lp |
| RTL | `rtl/dw/DW_lp_piped_prod_sum.v`, `rtl/dw/DW02_prod_sum.v`, `rtl/dw/cip_lp_piped.v`, `rtl/dw/cip_lp_pipe.v`, `rtl/dw/DW_pl_reg.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lp_piped_prod_sum_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Computes `sum` as the combinational DW02_prod_sum: the `num_inputs` products a_i·b_i (two's complement when `tc_mode` = 1), added mod 2^`sum_width`. The result passes through a managed pipeline of R = `in_reg` + (`stages` − 1) + `out_reg` registers with DW_lp_pipe_mgr flow control. R = 0 is combinational.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `a_width` | 8 | width of each a_i |
| `b_width` | 8 | width of each b_i |
| `num_inputs` | 2 | number of products |
| `sum_width` | 17 | width of `sum` |
| `id_width` | 8 | width of `launch_id` / `arrive_id` |
| `in_reg` | 0 | adds one register to R |
| `stages` | 2 | adds `stages` − 1 registers to R |
| `out_reg` | 0 | adds one register to R |
| `tc_mode` | 0 | 1: two's complement operands |
| `rst_mode` | 0 | 0 asynchronous, 1 synchronous `rst_n` |
| `op_iso_mode` | 0 | accepted and ignored |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low; asynchronous (`rst_mode` = 0) or synchronous (1); there is no `init_n` |
| `a` | input | `a_width*num_inputs` | packed a_i operands |
| `b` | input | `b_width*num_inputs` | packed b_i operands |
| `sum` | output | `sum_width` | Σ a_i·b_i mod 2^`sum_width`, valid while `arrive` = 1 |
| `launch` | input | 1 | the operands present now form a new operation |
| `launch_id` | input | `id_width` | ID carried with the operation |
| `pipe_full` | output | 1 | a launch could not be taken now |
| `pipe_ovf` | output | 1 | launch while full (dropped) |
| `accept_n` | input | 1 | downstream accepts the result, active low |
| `arrive` | output | 1 | the output stage holds a result |
| `arrive_id` | output | `id_width` | `launch_id` of that result |
| `push_out_n` | output | 1 | 0 when the result is pushed |
| `pipe_census` | output | `$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)` | number of stages holding data |

## Behaviour

- Function (library-defined): as DW02_prod_sum with `TC` = (`tc_mode` != 0): each product sign- (TC = 1) or zero-extended, total mod 2^`sum_width`.
- Pipeline (library-defined): R = `in_reg` + (`stages` − 1) + `out_reg` registers, managed as DW_lp_pipe_mgr with R stages (bubble collapsing, `pipe_full`/`pipe_ovf` combinational, `arrive_id` = launched ID). The result outputs are defined only while `arrive` = 1 (a don't-care in the checks otherwise).
- R = 0 (library-defined): combinational; `arrive` = `launch`, `arrive_id` = `launch_id`, `push_out_n` = ~(`launch` & ~`accept_n`); a launch that is not accepted is lost, so `pipe_full` = `accept_n`, `pipe_ovf` = `launch` & `accept_n`, `pipe_census` = 0.
- `rst_mode` (library-defined): 0 = asynchronous, 1 = synchronous `rst_n`, active low; there is no `init_n`.
- `op_iso_mode`: accepted and ignored (library-defined).

## Implementation

- Combinational `DW02_prod_sum` on the launched operands, followed by `cip_lp_piped`: R `DW_pl_reg` registers on the result (one `DW_pl_reg` with R + 1 stages), enabled by a `cip_lp_pipe` with R stages (`init_n` tied to 1).
- circt-abc's default flow does not retime ([retiming](../retiming.md)), so all R registers sit after the logic and the critical path is the whole combinational block.

## Verification

- Spec: random simulation, cycle by cycle, against the reference model `DW_lp_piped_prod_sum_ref` in `tests/spec/lp_ref.v` (the default sequential check: no `spec_hook`; procedural backward scans over per-stage arrays, written differently from the RTL). The model carries the operands through the stages and computes at the output with Verilog operators (the RTL computes first and registers the result).
- Manifest stimulus bias: `launch` 0.6, `accept_n` 0.35.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| a_width=4, b_width=4, num_inputs=3, sum_width=10, id_width=4, in_reg=0, stages=3, out_reg=0, tc_mode=0, rst_mode=0, op_iso_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 359 / 2880.3 um² |
| a_width=5, b_width=6, num_inputs=2, sum_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1, op_iso_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 402 / 3254.4 um² |
| a_width=3, b_width=3, num_inputs=4, sum_width=8, id_width=1, in_reg=0, stages=1, out_reg=0, tc_mode=1, rst_mode=0, op_iso_mode=0 | SIM_PASS | PASS / PASS | 201 / 1226.2 um² |
| a_width=8, b_width=8, num_inputs=2, sum_width=17, id_width=8, in_reg=0, stages=3, out_reg=0, tc_mode=1, rst_mode=0, op_iso_mode=0 (`sim_only`) | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 990 / 8386.8 um² |

Planted bugs (controls) touching this block or the helpers it uses (rows naming another block run on that block, not on this one):

| control config | file | mutation | what |
|---|---|---|---|
| DW_lp_pipe_mgr stages=4, id_width=3 | `rtl/dw/cip_lp_pipe.v` | `assign leave[i] = v[i] & can[i+1];` → `assign leave[i] = v[i] & ~v[i+1];` | no bubble collapsing behind a draining stage |
| DW_lp_piped_div a_width=8, b_width=4, id_width=2, in_reg=1, stages=2, out_reg=0, tc_mode=1, rst_mode=1, rem_mode=0 | `rtl/dw/cip_lp_pipe.v` | `assign arrive_id   = id[(stages-1)*id_width +: id_width];` → `assign arrive_id   = id[id_width-1:0];` | arrive_id taken from the first stage |
| DW_lp_piped_prod_sum a_width=5, b_width=6, num_inputs=2, sum_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1 | `rtl/dw/cip_lp_pipe.v` | `assign can[i]         = ~v[i] \| leave[i];` → `assign can[i]         = ~v[i];` | a full stage cannot load while its data leaves (throughput halved, ids/data still in order) |
| DW_lp_piped_mult a_width=5, b_width=5, id_width=3, in_reg=0, stages=1, out_reg=0, tc_mode=1, rst_mode=0 | `rtl/dw/cip_lp_piped.v` | `assign pipe_full   = acc_n;` → `assign pipe_full   = 1'b0;` | zero-register pipe never reports full |
| DW02_prod_sum A_width=5, B_width=5, num_inputs=3, SUM_width=12 | `rtl/dw/DW02_prod_sum.v` | `{{(XW-P+1){TC & prod[i*P+P-1]}}` → `{{(XW-P+1){prod[i*P+P-1]}}` | unsigned products sign-extended |
| DW_pl_reg width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 | `rtl/dw/DW_pl_reg.v` | `assign nx[i*width +: width] = enable[i] ?` → `assign nx[i*width +: width] = enable[0] ?` | every stage loads on enable[0] |

### Formal (phase 2)

- Properties: `tests/formal/lp/DW_lp_piped_prod_sum_props.v` (port level, from the contract), harness `tests/formal/lp/DW_lp_piped_prod_sum_fv.v`, settings `tests/formal/lp/DW_lp_piped_prod_sum.formal.yaml`.
- What they check: R = in_reg + stages − 1 + out_reg; R ≥ 1: ghost valid bit per stage rebuilt from `launch`/`accept_n` by the documented stage-movement rule, against `arrive`, `push_out_n`, `pipe_census`, `pipe_full` and `pipe_ovf` (combinational, also while an asynchronous `rst_n` is low) for R stages; no loss and order: one arbitrary accepted launch is tracked; it stays inside behind exactly the launches accepted before it, reaches the output only after they have been pushed, and arrives there with its `launch_id`, and sum equals the ghost sum of the num_inputs products (every word sign- or zero-extended, mod 2^sum_width); bounded latency: while `accept_n` stays 0 it reaches the output stage one stage per cycle; rst_mode 0 (asynchronous) / 1 (synchronous) empties the pipeline and clears the ids. R = 0: the combinational row (arrive = launch, arrive_id = launch_id, push_out_n, pipe_full = accept_n, pipe_ovf, census 0) and the same function on the inputs.
- Configurations: {4, 4, 3, 10, 4, 0, 3, 0, 0, 0, 0}, {5, 6, 2, 9, 2, 1, 2, 1, 1, 1, 0}, {3, 3, 4, 8, 1, 0, 1, 0, 1, 0, 0}, {3, 3, 2, 7, 2, 0, 1, 1, 0, 1, 1} (a_width, b_width, num_inputs, sum_width, id_width, in_reg, stages, out_reg, tc_mode, rst_mode, op_iso_mode): R = 2, 3, 0, 1; a sum narrower than one product.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_lp_piped_prod_sum --out results/formal_lp`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: no load into a stage whose data leaves (`tests/controls.d/lp.yaml`); tc_mode ignored, arrive while any stage holds data (`tests/controls.d/formal_lp.yaml`) — all caught.

## Example

```verilog
DW_lp_piped_prod_sum #(.a_width(8), .b_width(8), .num_inputs(2), .sum_width(17),
                       .id_width(8), .in_reg(0), .stages(2), .out_reg(0),
                       .tc_mode(0), .rst_mode(0), .op_iso_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .a(a), .b(b), .sum(sum),
  .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
  .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
  .push_out_n(push_out_n), .pipe_census(pipe_census));
```
