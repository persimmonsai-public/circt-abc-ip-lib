# DW_lp_pipe_mgr — pipeline manager with bubble collapsing and per-stage enables

[Index](README.md) · [Family: Low-power (pipeline management)](../families/lp.md)

| | |
|---|---|
| Family | lp |
| RTL | `rtl/dw/DW_lp_pipe_mgr.v`, `rtl/dw/cip_lp_pipe.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lp_pipe_mgr_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Tracks which of `stages` datapath pipeline registers hold valid data and generates one load enable per register (`pipe_en_bus`), so empty stages are not clocked. Each launched operation carries a `launch_id`, which reappears on `arrive_id` when the operation reaches the output stage. Downstream flow control is `accept_n`/`push_out_n`: while the output is not accepted, data behind it moves forward into empty stages ("bubble collapsing"). The public template uses `pipe_en_bus[stages-1:0]` to drive the `enable` bus of a `DW_pl_reg` (bit i enables pipeline register i).

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `stages` | 2 | number of pipeline stages (registers) managed |
| `id_width` | 2 | width of `launch_id` / `arrive_id` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low, asynchronous; empties the pipeline and clears the IDs |
| `init_n` | input | 1 | synchronous initialisation, active low; empties the pipeline (IDs not cleared) |
| `launch` | input | 1 | a new operation enters stage 0 |
| `launch_id` | input | `id_width` | ID carried with the launched operation |
| `pipe_full` | output | 1 | a launch could not be taken now |
| `pipe_ovf` | output | 1 | launch while `pipe_full` (that launch is dropped) |
| `pipe_en_bus` | output | `stages` | bit i = 1 when stage i loads at this edge |
| `accept_n` | input | 1 | downstream accepts the output, active low |
| `arrive` | output | 1 | the output stage holds data |
| `arrive_id` | output | `id_width` | `launch_id` of the operation in the output stage |
| `push_out_n` | output | 1 | 0 when the output is pushed (holds data and `accept_n` = 0) |
| `pipe_census` | output | `$clog2(stages+1)` | number of stages holding data |

## Behaviour

- Stage `stages`−1 is the output. It is pushed (`push_out_n` = 0) when it holds data and `accept_n` = 0 (library-defined).
- A stage loads when the stage before it (stage 0: `launch`) holds data and it is empty or its own data leaves at the same edge; `pipe_en_bus[i]` = 1 exactly then. An empty stage is never enabled (library-defined).
- `pipe_full` and `pipe_ovf` are combinational: `pipe_full` = every stage holds data and the output is not pushed; `pipe_ovf` = `launch & pipe_full`, and that launch is dropped (library-defined).
- `arrive` = output stage holds data; `arrive_id` = the `launch_id` it was launched with; `pipe_census` = number of stages holding data (library-defined).
- `rst_n` asynchronous, `init_n` synchronous, both active low; both empty the pipeline. IDs are cleared by `rst_n` only (library-defined). There is no `rst_mode` parameter.
- `pipe_census` width is `bit_width(stages+1)` per the public `.vhd` template.

## Implementation

- Thin wrapper: instantiates `cip_lp_pipe #(stages, id_width, 0)` (rst_mode 0 = asynchronous reset).
- `cip_lp_pipe` keeps one valid bit and one ID per stage; a single backward ripple of `can`/`leave` signals from the output decides which stages load.
- `pipe_census` is a population count of the valid bits.

## Verification

- Spec: random simulation, cycle by cycle, against the reference model `DW_lp_pipe_mgr_ref` in `tests/spec/lp_ref.v` (the default sequential check: no `spec_hook`; procedural backward scans over per-stage arrays, written differently from the RTL).
- Manifest stimulus bias: `init_n` 0.98, `launch` 0.6, `accept_n` 0.35.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).
- Results, 2026-10-28 run: the spec check passes (SIM_PASS) at all four configurations. The netlist check is PASS at stages=1, id_width=2, and BOUNDED(8) plus gate-level SIM_PASS at stages=2/4/7 (id_width 1/3/4), on both libraries. sky130hd cells: 11, 18, 57, 106 at stages 1, 2, 4, 7.

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| stages=4, id_width=3 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 57 / 688.2 um² |
| stages=1, id_width=2 | SIM_PASS | PASS / PASS | 11 / 131.4 um² |
| stages=2, id_width=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 18 / 187.7 um² |
| stages=7, id_width=4 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 106 / 1490.2 um² |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| DW_lp_pipe_mgr stages=4, id_width=3 | `rtl/dw/cip_lp_pipe.v` | `assign leave[i] = v[i] & can[i+1];` → `assign leave[i] = v[i] & ~v[i+1];` | no bubble collapsing behind a draining stage |
| DW_lp_pipe_mgr stages=2, id_width=1 | `rtl/dw/DW_lp_pipe_mgr.v` | `.init_n(init_n)` → `.init_n(1'b1)` | init_n ignored |
| DW_lp_piped_div a_width=8, b_width=4, id_width=2, in_reg=1, stages=2, out_reg=0, tc_mode=1, rst_mode=1, rem_mode=0 | `rtl/dw/cip_lp_pipe.v` | `assign arrive_id   = id[(stages-1)*id_width +: id_width];` → `assign arrive_id   = id[id_width-1:0];` | arrive_id taken from the first stage |
| DW_lp_piped_prod_sum a_width=5, b_width=6, num_inputs=2, sum_width=9, id_width=2, in_reg=1, stages=2, out_reg=1, tc_mode=1, rst_mode=1 | `rtl/dw/cip_lp_pipe.v` | `assign can[i]         = ~v[i] \| leave[i];` → `assign can[i]         = ~v[i];` | a full stage cannot load while its data leaves (throughput halved, ids/data still in order) |

### Formal (phase 2)

- Properties: `tests/formal/lp/DW_lp_pipe_mgr_props.v` (port level, from the contract), harness `tests/formal/lp/DW_lp_pipe_mgr_fv.v`, settings `tests/formal/lp/DW_lp_pipe_mgr.formal.yaml`.
- What they check: ghost valid bit per stage rebuilt from `launch`/`accept_n` by the documented stage-movement rule, against `arrive`, `push_out_n`, `pipe_census`, `pipe_full` and `pipe_ovf` (combinational, also while an asynchronous `rst_n` is low); `pipe_en_bus[i]` equal to the stage-loads rule while `rst_n` = `init_n` = 1, and never 1 for an empty source in any cycle; no loss and order: one arbitrary accepted launch is tracked; it stays inside behind exactly the launches accepted before it, reaches the output only after they have been pushed, and arrives there with its `launch_id`; bounded latency: while `accept_n` stays 0 it reaches the output stage one stage per cycle; `rst_n` (asynchronous) and `init_n` (synchronous) empty the pipeline; `arrive_id` = 0 while `rst_n` is low and after it until an id reaches the output stage.
- Configurations: the four manifest ones: {4, 3}, {1, 2}, {2, 1}, {7, 4} (stages, id_width).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_lp_pipe_mgr --out results/formal_lp`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 6: no bubble collapsing behind a draining stage, init_n ignored (`tests/controls.d/lp.yaml`); an empty source enabling the next stage, `rst_n` made synchronous, `pipe_ovf` without a launch, `pipe_census` missing stage 0 (`tests/controls.d/formal_lp.yaml`). The DW_lp_piped_div / _prod_sum rows above (`arrive_id` from the first stage, no load into a leaving stage) are checked on those blocks. All caught.
- Contract reading: `pipe_en_bus` follows the stage-movement rule even while `init_n` (or an asynchronous `rst_n`) is low, when nothing is actually loaded (bit 0 = `launch`). The properties check "exactly when stage i loads" only in normal operation; "never for an empty source" holds in every cycle.

## Example

```verilog
DW_lp_pipe_mgr #(.stages(2), .id_width(2)) u0 (
  .clk(clk), .rst_n(rst_n), .init_n(init_n),
  .launch(launch), .launch_id(launch_id),
  .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .pipe_en_bus(pipe_en_bus),
  .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
  .push_out_n(push_out_n), .pipe_census(pipe_census));
```
