# DW_lp_piped_fp_add — managed pipelined floating-point adder

[Index](README.md) · [Family: Low-power (pipeline management)](../families/lp.md)

| | |
|---|---|
| Family | lp |
| RTL | `rtl/dw/DW_lp_piped_fp_add.v`, `rtl/dw/DW_fp_add.v`, `rtl/dw/cip_lp_piped.v`, `rtl/dw/cip_lp_pipe.v`, `rtl/dw/DW_pl_reg.v`, `rtl/dw/cip_fp_add.v`, `rtl/dw/cip_fp_dec.v`, `rtl/dw/cip_fp_rsh.v`, `rtl/dw/cip_fp_lzc.v`, `rtl/dw/cip_fp_rnd.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lp_piped_fp_add_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Computes `z` and `status` as the combinational DW_fp_add (`ieee_compliance`) and passes `{status, z}` through a managed pipeline of R = `in_reg` + (`stages` − 1) + `out_reg` registers with DW_lp_pipe_mgr flow control. With `no_pm` = 1 (the default) there is no flow control. R = 0 is combinational.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `sig_width` | 23 | fraction (significand) bits |
| `exp_width` | 8 | exponent bits |
| `ieee_compliance` | 0 | passed to the DW_fp_* core |
| `op_iso_mode` | 0 | accepted and ignored |
| `id_width` | 8 | width of `launch_id` / `arrive_id` |
| `in_reg` | 0 | adds one register to R |
| `stages` | 4 | adds `stages` − 1 registers to R |
| `out_reg` | 0 | adds one register to R |
| `no_pm` | 1 | 1: no flow control (`accept_n` ignored) |
| `rst_mode` | 0 | 0 asynchronous, 1 synchronous `rst_n` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low; asynchronous (`rst_mode` = 0) or synchronous (1); there is no `init_n` |
| `a` | input | `sig_width+exp_width+1` | operand |
| `b` | input | `sig_width+exp_width+1` | operand |
| `rnd` | input | 3 | rounding mode (DW_fp convention) |
| `z` | output | `sig_width+exp_width+1` | result, valid while `arrive` = 1 |
| `status` | output | 8 | status flags, valid while `arrive` = 1 |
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

- Function (library-defined): z and status as DW_fp_add, with its `rnd`/status conventions ([fp family](../families/fp.md), [DW_fp_add](DW_fp_add.md)).
- Pipeline (library-defined): R = `in_reg` + (`stages` − 1) + `out_reg` registers, managed as DW_lp_pipe_mgr with R stages (bubble collapsing, `pipe_full`/`pipe_ovf` combinational, `arrive_id` = launched ID). The result outputs are defined only while `arrive` = 1 (a don't-care in the checks otherwise).
- R = 0 (library-defined): combinational; `arrive` = `launch`, `arrive_id` = `launch_id`, `push_out_n` = ~(`launch` & ~`accept_n`); a launch that is not accepted is lost, so `pipe_full` = `accept_n`, `pipe_ovf` = `launch` & `accept_n`, `pipe_census` = 0 (with `no_pm` = 1, `accept_n` is read as 0 here too, so `pipe_full` = `pipe_ovf` = 0).
- `no_pm` (library-defined): 1, the template default, means no flow control: `accept_n` is ignored (read as 0), every result is pushed as it arrives and the pipeline never stalls.
- `rst_mode` (library-defined): 0 = asynchronous, 1 = synchronous `rst_n`, active low; there is no `init_n`.
- `op_iso_mode`: accepted and ignored (library-defined).

## Implementation

- Combinational `DW_fp_add` on the launched operands, followed by `cip_lp_piped`: R `DW_pl_reg` registers on the result (one `DW_pl_reg` with R + 1 stages), enabled by a `cip_lp_pipe` with R stages (`init_n` tied to 1).
- circt-abc's default flow does not retime ([retiming](../retiming.md)), so all R registers sit after the logic and the critical path is the whole combinational block.

## Verification

- Spec: random simulation, cycle by cycle, against the reference model `DW_lp_piped_fp_add_ref` in `tests/spec/lp_ref.v` (the default sequential check: no `spec_hook`; procedural backward scans over per-stage arrays, written differently from the RTL). The model carries the operands (and `rnd`) through the stages and applies the same combinational DW_fp_* block at the output, so it checks pipeline and flow control; the arithmetic is covered by that block's own exact spec check (`flow/hooks/fp.py`).
- Manifest stimulus bias: `launch` 0.6, `accept_n` 0.35.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| sig_width=3, exp_width=4, ieee_compliance=1, op_iso_mode=0, id_width=4, in_reg=0, stages=2, out_reg=1, no_pm=0, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 459 / 3513.4 um² |
| sig_width=2, exp_width=3, ieee_compliance=1, op_iso_mode=0, id_width=1, in_reg=0, stages=1, out_reg=0, no_pm=0, rst_mode=0 | SIM_PASS | PASS / PASS | 265 / 1667.8 um² |
| sig_width=10, exp_width=5, ieee_compliance=1, op_iso_mode=0, id_width=8, in_reg=0, stages=4, out_reg=0, no_pm=1, rst_mode=0 (`sim_only`) | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 931 / 7727.4 um² |

Planted bugs (controls) touching this block or the helpers it uses (rows naming another block run on that block, not on this one):

| control config | file | mutation | what |
|---|---|---|---|
| sig_width=3, exp_width=4, ieee_compliance=1, id_width=4, in_reg=0, stages=2, out_reg=1, no_pm=0, rst_mode=1 | `rtl/dw/DW_lp_piped_fp_add.v` | `.d({sc, zc}), .q({status, z})` → `.d({sc, zc}), .q({z, status})` | z and status swapped at the output (fp(3,4): both 8 bits) |
| DW_lp_pipe_mgr stages=4, id_width=3 | `rtl/dw/cip_lp_pipe.v` | `assign leave[i] = v[i] & can[i+1];` → `assign leave[i] = v[i] & ~v[i+1];` | no bubble collapsing behind a draining stage |
| DW_lp_piped_div a_width=8, b_width=4, id_width=2, in_reg=1, stages=2, out_reg=0, tc_mode=1, rst_mode=1, rem_mode=0 | `rtl/dw/cip_lp_pipe.v` | `assign arrive_id   = id[(stages-1)*id_width +: id_width];` → `assign arrive_id   = id[id_width-1:0];` | arrive_id taken from the first stage |
| DW_lp_piped_prod_sum a_width=5, b_width=6, num_inputs=2, sum_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1 | `rtl/dw/cip_lp_pipe.v` | `assign can[i]         = ~v[i] \| leave[i];` → `assign can[i]         = ~v[i];` | a full stage cannot load while its data leaves (throughput halved, ids/data still in order) |
| DW_lp_piped_mult a_width=5, b_width=5, id_width=3, in_reg=0, stages=1, out_reg=0, tc_mode=1, rst_mode=0 | `rtl/dw/cip_lp_piped.v` | `assign pipe_full   = acc_n;` → `assign pipe_full   = 1'b0;` | zero-register pipe never reports full |
| DW_pl_reg width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 | `rtl/dw/DW_pl_reg.v` | `assign nx[i*width +: width] = enable[i] ?` → `assign nx[i*width +: width] = enable[0] ?` | every stage loads on enable[0] |
| DW_fp_add sig_width=2, exp_width=3, ieee_compliance=1 | `rtl/dw/cip_fp_rnd.v` | `wire inc = rne ? (g & (sk \| kept[0]))` → `wire inc = rne ? (g & sk)` | RNE ties round down instead of to even |
| DW_fp_mult sig_width=2, exp_width=3, ieee_compliance=1 | `rtl/dw/cip_fp_rnd.v` | `assign tiny = ~mz & den & ~((E == {EW{1'b0}}) & carry_u);` → `assign tiny = ~mz & den;` | tininess detected before rounding |
| DW_fp_sub sig_width=3, exp_width=4, ieee_compliance=1 | `rtl/dw/cip_fp_add.v` | `wire zsign = esub ? (rnd == 3'd3) : sa;` → `wire zsign = esub ? 1'b0 : sa;` | exact-zero difference is +0 even when rounding toward -inf |
| DW_fp_add sig_width=10, exp_width=5, ieee_compliance=1 | `rtl/dw/cip_fp_rnd.v` | `: (rnd == 3'd4) ? g` → `: (rnd == 3'd4) ? (g & (sk \| kept[0]))` | rnd=4 (ties away) behaves like nearest-even (fp16, random vectors) |

### Formal (phase 2)

- Properties: `tests/formal/lp/DW_lp_piped_fp_add_props.v` (port level, from the contract), harness `tests/formal/lp/DW_lp_piped_fp_add_fv.v`, settings `tests/formal/lp/DW_lp_piped_fp_add.formal.yaml`.
- What they check: the pipeline-manager contract against ghost per-stage valid bits rebuilt from `launch`/`accept_n` (stage movement with bubble collapsing): `arrive`, `push_out_n`, `pipe_census`, `pipe_full`, `pipe_ovf` (that launch dropped); no loss and order (one arbitrary accepted launch is tracked: it reaches the output only after the launches ahead of it were pushed, with its `launch_id`, is pushed exactly once, never earlier than R cycles after launch, and exactly R cycles after launch while `accept_n` stays 0); the result: when the tracked launch arrives, `z` and `status` equal DW_fp_add (same parameters, instantiated in the property module) of the a, b and `rnd` present at its launch; R = 0 combinational (`arrive` = `launch`, `pipe_full` = `accept_n`, ...); `no_pm` = 1 ignoring `accept_n` (never full, `push_out_n` = ~`arrive`); `rst_mode` 0 (pipeline empty while `rst_n` = 0) and 1.
- Configurations: {3, 4, 0, 2, 1, 0, 1}, {2, 3, 0, 1, 0, 0, 0}, {2, 3, 0, 1, 0, 1, 1}, {2, 3, 0, 2, 0, 0, 0}, {2, 3, 1, 3, 1, 1, 1}, {10, 5, 0, 4, 0, 1, 0} (sig_width, exp_width, in_reg, stages, out_reg, no_pm, rst_mode): R = 0 (both `no_pm`), 1, 2, 3 and 4, both `no_pm`, both `rst_mode`; the manifest configurations unchanged, including the fp16 one.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_lp_piped_fp_add`): PROVEN (abc pdr, no helper invariants) and COVERED at all 6. The reference DW_fp_add sees the same inputs as the DUT's, so the solver only relates two identical circuits and the proof closes in seconds even at fp16; the property checks that the pipeline delivers the right launch's result, while the arithmetic itself is covered by DW_fp_add's own exact spec check.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: z and status swapped at the output (`tests/controls.d/lp.yaml`); operand b replaced by a (fp16), zero-register pipe pushing although accept_n = 1, data registers clocked every cycle so results run ahead of their valid bits while stalled (`tests/controls.d/formal_lpfp.yaml`) — all caught.

## Example

```verilog
DW_lp_piped_fp_add #(.sig_width(23), .exp_width(8), .ieee_compliance(0), .op_iso_mode(0),
  .id_width(8), .in_reg(0), .stages(4), .out_reg(0), .no_pm(1), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .a(a), .b(b), .rnd(rnd), .z(z), .status(status),
  .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
  .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
  .push_out_n(push_out_n), .pipe_census(pipe_census));
```
