# DW_lp_cntr_updn_df — loadable up/down counter with dynamic terminal-count flag

[Index](README.md) · [Family: Low-power (pipeline management)](../families/lp.md)

| | |
|---|---|
| Family | lp |
| RTL | `rtl/dw/DW_lp_cntr_updn_df.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_lp_cntr_updn_df_inst.v |
| Verification status | Not yet regressed (elaboration-checked only) |

## Function

A `width`-bit counter: `ld_n` = 0 loads `ld_count` synchronously (priority over `enable`); otherwise `enable` = 1 counts up (`up_dn` = 1) or down (`up_dn` = 0) by 1, mod 2^`width`, and the count holds when `enable` = 0. `term_count_n` flags `count` == `term_val`; `term_val` is a port, so the terminal value is dynamic. The count wraps; `term_val` never stops or reloads it.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |
| `rst_mode` | 0 | 0 asynchronous, 1 synchronous `rst_n` |
| `reg_trmcnt` | 0 | 0: combinational `term_count_n`; 1: registered |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low; asynchronous (`rst_mode` = 0) or synchronous (1); clears `count` |
| `enable` | input | 1 | 1: count by 1 |
| `up_dn` | input | 1 | 1: count up, 0: count down |
| `ld_n` | input | 1 | 0: load `ld_count` (synchronous, priority over `enable`) |
| `ld_count` | input | `width` | load value |
| `term_val` | input | `width` | terminal value compared with the count |
| `count` | output | `width` | counter value |
| `term_count_n` | output | 1 | 0 when `count` == `term_val` (see `reg_trmcnt`) |

## Behaviour

- Counting (library-defined): `ld_n` = 0 loads `ld_count` (synchronous, over `enable`); `enable` = 1 counts by 1 (`up_dn` = 1 up, 0 down), wrapping mod 2^`width`; `term_val` never stops or reloads the count.
- `term_count_n` (library-defined): 0 when `count` == `term_val`. `reg_trmcnt` = 0: combinational compare. `reg_trmcnt` = 1: a register loaded at every edge with the compare of the next count against the current `term_val`, so it matches the combinational flag one cycle later only if `term_val` is unchanged; 1 after reset.
- `rst_mode` (library-defined): 0 = asynchronous, 1 = synchronous `rst_n`, active low; `count` resets to 0.

## Implementation

- Single `count_q` register with next-state mux `!ld_n ? ld_count : (enable ? nxt : count_q)`, `nxt` = `up_dn ? count_q + 1 : count_q - 1`.
- One extra flag register `tc_q` (`count_d != term_val`), selected onto `term_count_n` when `reg_trmcnt` != 0. No other helpers.

## Verification

- Spec: random simulation, cycle by cycle, against `DW_lp_cntr_updn_df_ref` (a wrapper of the shared `lp_cntr_ref`) in `tests/spec/lp_ref.v`: an integer count, the registered flag being the compare made at the previous edge with that edge's `term_val`.
- Manifest: small widths so `term_val` is hit often; stimulus bias `enable` 0.8, `ld_n` 0.92, `up_dn` 0.6.
- Netlist: sequential equivalence (`equiv_make`/`equiv_simple`/`equiv_induct`) of the sky130hd and nangate45 netlists with the RTL; `sim_only` configurations skip the SAT proof (doc/flow.md).

Manifest configurations (none has been through the regression yet; results/summary.md has no rows for this block):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=3, rst_mode=1, reg_trmcnt=0 | not yet regressed | not yet regressed | — |
| width=4, rst_mode=0, reg_trmcnt=1 | not yet regressed | not yet regressed | — |
| width=10, rst_mode=1, reg_trmcnt=0 | not yet regressed | not yet regressed | — |

Planted bugs (controls) touching this block or the helpers it uses:

| control config | file | mutation | what |
|---|---|---|---|
| width=3, rst_mode=1, reg_trmcnt=0 | `rtl/dw/DW_lp_cntr_updn_df.v` | `wire [width-1:0] count_d = !ld_n ? ld_count : (enable ? nxt : count_q);` → `wire [width-1:0] count_d = enable ? nxt : (!ld_n ? ld_count : count_q);` | enable has priority over load |

### Formal (phase 1)

- Properties: `tests/formal/lp/DW_lp_cntr_updn_df_props.v` (port level, from the contract), harness `tests/formal/lp/DW_lp_cntr_updn_df_fv.v`, settings `tests/formal/lp/DW_lp_cntr_updn_df.formal.yaml`.
- What they check: rst_mode 0 (count 0 at once while rst_n is low) and 1 (after the edge); ld_n over enable; count up / down by one with wrap, or hold; reg_trmcnt 0: term_count_n = (count != term_val); reg_trmcnt 1: term_count_n = (count != term_val at the last edge), 1 in and after reset. Covers: wrap both ways, a load, the flag (also following a moving term_val), reset from a non-zero count.
- Configurations: every manifest configuration: (width, rst_mode, reg_trmcnt) = (3, 1, 0), (4, 0, 1), (10, 1, 0).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_lp_cntr_updn_df`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: enable over load (`tests/controls.d/lp.yaml`); up_dn inverted, asynchronous reset made synchronous, reg_trmcnt = 1 giving the combinational flag (`tests/controls.d/formal_cntr.yaml`) — all caught.

## Example

```verilog
DW_lp_cntr_updn_df #(.width(8), .rst_mode(0), .reg_trmcnt(0)) u0 (
  .clk(clk), .rst_n(rst_n), .enable(enable), .up_dn(up_dn), .ld_n(ld_n),
  .ld_count(ld_count), .term_val(term_val), .count(count), .term_count_n(term_count_n));
```
