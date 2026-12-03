# DW_lp_fifo_1c_df — single-clock FIFO with dynamic, event-driven flags

[Index](README.md) · [Family: Low-power (pipeline management)](../families/lp.md)

| | |
|---|---|
| Family | lp |
| RTL | `rtl/dw/DW_lp_fifo_1c_df.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lp_fifo_1c_df_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

A single-clock first-word fall-through FIFO of `depth` words of `width` bits. `data_out` is the oldest word with no read latency. The almost-empty and almost-full thresholds come from the `ae_level` / `af_level` ports and those flags are registers recomputed only when the word count changes or `level_change` = 1. Storage is flip-flops; `mem_mode`, `arch_type` and `ram_re_ext` are accepted and ignored.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `depth` | 8 | number of words |
| `mem_mode` | 3 | accepted and ignored |
| `arch_type` | 1 | accepted and ignored |
| `af_from_top` | 1 | 1: almost_full when n ≥ depth − af_level; 0: when n ≥ af_level |
| `ram_re_ext` | 0 | accepted and ignored |
| `err_mode` | 0 | 0, 1: error latched until reset/init; 2: that cycle only |
| `rst_mode` | 0 | 0 asynchronous, 1 synchronous `rst_n` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `init_n` | input | 1 | synchronous initialisation, active low |
| `ae_level` | input | `$clog2(depth+1)` | almost-empty level |
| `af_level` | input | `$clog2(depth+1)` | almost-full level |
| `level_change` | input | 1 | 1: recompute the almost flags at this edge |
| `push_n` | input | 1 | push, active low |
| `data_in` | input | `width` | write data |
| `pop_n` | input | 1 | pop, active low |
| `data_out` | output | `width` | oldest word; undefined while empty |
| `word_cnt` | output | `$clog2(depth+1)` | number of words n |
| `empty` | output | 1 | n == 0 |
| `almost_empty` | output | 1 | registered n ≤ `ae_level` |
| `half_full` | output | 1 | n ≥ (depth+1)/2 |
| `almost_full` | output | 1 | registered almost-full flag |
| `full` | output | 1 | n == depth |
| `error` | output | 1 | push while full without pop, or pop while empty |

## Behaviour

- Data path (library-defined): first-word fall-through; `data_out` is the oldest word with no read latency, undefined while empty. A push when full is accepted only with a pop in the same cycle; a pop when empty is ignored.
- Flags (library-defined): `word_cnt` = n; `empty`, `full`, `half_full` (n ≥ (depth+1)/2) follow n. `almost_empty` (n ≤ `ae_level`) and `almost_full` (n ≥ depth − `af_level` with `af_from_top` = 1, n ≥ `af_level` with 0) are registers recomputed only at an edge where n changes or `level_change` = 1, from the next n and the level ports at that edge; otherwise they hold.
- `error` (library-defined): push while full without a pop, or pop while empty; `err_mode` 0/1 latch it, 2 shows that cycle only (as DW_fifo_s1_df).
- Resets (library-defined): `rst_mode` 0/1 = asynchronous/synchronous `rst_n`; `init_n` synchronous; both active low, both empty the FIFO (`almost_empty` = 1, `almost_full` = 0, `error` = 0). The storage itself is not reset.
- `mem_mode`, `arch_type`, `ram_re_ext`: accepted and ignored (library-defined).

## Implementation

- Flip-flop array `mem[0:depth-1]` written on push, read combinationally at the read pointer.
- Wrapping write/read pointers (`$clog2(depth)` bits, 1 for depth = 1) and a `$clog2(depth+1)`-bit count; `almost_full` with `af_from_top` = 1 is computed as n + af_level ≥ depth (no wrap).

## Verification

- Spec: reference model `DW_lp_fifo_1c_df_ref` in `tests/spec/lp_ref.v` (a shift queue with an integer count; almost flags re-evaluated only on a count change or `level_change`), driven by the memory family's phased-stimulus hook `mem:spec` (`flow/hooks/mem.py`) for flag coverage.
- Manifest: `dont_care: {data_out: empty}`; `x_cover`: empty, full, almost_empty, almost_full, half_full, error; bias `init_n` 0.995, `level_change` 0.1; `x_reset_p` 0.0005.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md). Per doc/flow.md, FIFO memories whose induction does not close get a bounded proof from reset (`BOUNDED(n)`) plus gate-level simulation.

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, depth=8, mem_mode=3, arch_type=1, af_from_top=1, ram_re_ext=0, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 255 / 3083.0 um² |
| width=5, depth=5, mem_mode=0, arch_type=0, af_from_top=0, ram_re_ext=0, err_mode=2, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 160 / 1614.0 um² |
| width=12, depth=16, mem_mode=1, arch_type=1, af_from_top=1, ram_re_ext=1, err_mode=1, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 632 / 7898.8 um² |
| width=3, depth=2, mem_mode=3, arch_type=1, af_from_top=0, ram_re_ext=0, err_mode=0, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 56 / 548.0 um² |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| width=8, depth=8, mem_mode=3, arch_type=1, af_from_top=1, ram_re_ext=0, err_mode=0, rst_mode=0 | `rtl/dw/DW_lp_fifo_1c_df.v` | `wire          upd   = (push != pop) \| level_change;` → `wire          upd   = (push != pop);` | level_change ignored (flags miss a level update) |
| width=5, depth=5, mem_mode=0, arch_type=0, af_from_top=0, ram_re_ext=0, err_mode=2, rst_mode=1 | `rtl/dw/DW_lp_fifo_1c_df.v` | `: (cnt_d >= af_level);` → `: (cnt_d > af_level);` | almost_full (af_from_top = 0) off by one |

### Formal (phase 1)

- Properties: `tests/formal/lp/DW_lp_fifo_1c_df_props.v` (port level, from the contract), harness `tests/formal/lp/DW_lp_fifo_1c_df_fv.v`, settings `tests/formal/lp/DW_lp_fifo_1c_df.formal.yaml`.
- What they check: word count and `word_cnt`; empty/full/half_full; the registered almost flags against a ghost copy recomputed only on a word-count change or `level_change`, from the next count and the level ports (both `af_from_top` modes, any level value, levels changing every cycle), holding otherwise; error per err_mode; `rst_n` and `init_n` emptying the FIFO (almost_empty 1, almost_full 0, error 0); first-word fall-through data integrity and FIFO order (one arbitrary pushed word is tracked to the head).
- Configurations: {8, 8, 3, 1, 1, 0, 0, 0}, {5, 5, 0, 0, 0, 0, 2, 1}, {2, 16, 1, 1, 1, 1, 1, 0}, {3, 2, 3, 1, 0, 0, 0, 1} (width, depth, mem_mode, arch_type, af_from_top, ram_re_ext, err_mode, rst_mode): the manifest ones with the 12-bit width at depth 16 narrowed to 2.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_lp_fifo_1c_df`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 5: level_change ignored, almost_full (af_from_top = 0) off by one (`tests/controls.d/lp.yaml`); read pointer wrapping one slot late at depth 5, almost_empty computed from the current instead of the next count, error not latched in err_mode 0 (`tests/controls.d/formal_fifo1.yaml`) — all caught.

## Example

```verilog
DW_lp_fifo_1c_df #(.width(8), .depth(8), .mem_mode(3), .arch_type(1), .af_from_top(1),
                   .ram_re_ext(0), .err_mode(0), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .init_n(init_n),
  .ae_level(ae_level), .af_level(af_level), .level_change(level_change),
  .push_n(push_n), .data_in(data_in), .pop_n(pop_n), .data_out(data_out),
  .word_cnt(word_cnt), .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .error(error));
```
