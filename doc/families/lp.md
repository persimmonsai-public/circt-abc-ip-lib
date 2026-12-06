# Low-power family: pipeline management and the blocks built on it

Files: `rtl/dw/` (one module per block). Checks: `tests/spec/lp_ref.v`
(sequential reference models), `tests/manifest.d/lp.yaml`,
`tests/controls.d/lp.yaml`.

## Interface sources

Every DesignWare name below was confirmed from its public instantiation
template, `https://www.synopsys.com/dw/doc.php/doc/dwf/examples/<NAME>_inst.v`
(generic names and the `pipe_census` width from the matching
`_inst.vhd`). Legal ranges: chisel-interface (Apache-2.0) where it lists
the block. Nothing else was used.

| block | template | ChipWare |
|---|---|---|
| DW_lp_pipe_mgr | `DW_lp_pipe_mgr_inst.v` / `.vhd` (`pipe_census` is `bit_width(stages+1)` bits; read here as ceil(log2(stages+1)), which matches the template's 3 bits at stages = 4) | — (not in the ChipWare tables) |
| DW_piped_mac | `DW_piped_mac_inst.v` / `.vhd` (`pipe_census` is 3 bits) | — |
| DW_lp_cntr_up_df, DW_lp_cntr_updn_df | `<name>_inst.v` | — |
| DW_lp_fifo_1c_df | `DW_lp_fifo_1c_df_inst.v` (level ports and `word_cnt` are `log2(depth+1)` bits) | — |
| DW_lp_piped_fp_mult, DW_lp_piped_fp_add, DW_lp_piped_fp_div, DW_lp_piped_fp_sum3 | `<name>_inst.v` (same `pipe_census` width; `no_pm` defaults to 1) | — |
| DW_lp_piped_mult, DW_lp_piped_div, DW_lp_piped_sqrt, DW_lp_piped_prod_sum | `<name>_inst.v` / `.vhd` (`pipe_census` is `bit_width(max(1, in_reg+(stages-1)+out_reg)+1)` bits) | — |

The `DW_lp_pipe_mgr` template is the main source of behaviour here: it
drives `DW_pl_reg #(.., in_reg = 0, stages, out_reg = 1, ..)`'s `enable`
bus with `pipe_en_bus[stages-1:0]`, so bit i of the bus enables pipeline
register i, and the manager owns the valid/ID tracking and the
`accept_n`/`push_out_n` downstream flow control.

## Architecture notes

- **DW_lp_pipe_mgr** keeps one valid bit and one ID per stage. A single
  backward ripple from the output decides which stages load, so data
  moves into bubbles while the output is stalled ("bubble collapsing"),
  and an empty stage is never enabled.
- **DW_piped_mac** is a DW_lp_pipe_mgr with `popcount(pipe_reg) + 1`
  stages, a DW_pl_reg for the operand registers and the accumulator as
  the last stage. The registers hold the operands, so circt-abc, which
  does not retime by default, leaves the whole multiply-add in front of `acc`.
- **DW_lp_piped_\*** are the combinational block (DW02_mult, DW_div,
  DW_sqrt, DW02_prod_sum) followed by `cip_lp_piped`: R = in_reg +
  (stages − 1) + out_reg DW_pl_reg registers on the result, enabled by
  the manager (`cip_lp_pipe`, which DW_lp_pipe_mgr wraps with an
  asynchronous reset). Again no retiming, so the critical path is the
  whole combinational block.

## Library-defined behaviour

The public material gives port and parameter names, and the template's
use of `pipe_en_bus`. Every choice below is this library's and is pinned
by `lp_ref.v`.

| block | where the public material is silent | this library |
|---|---|---|
| DW_lp_pipe_mgr | stage movement | stage stages−1 is the output. It is pushed (push_out_n = 0) when it holds data and accept_n = 0. A stage loads when the stage before it (stage 0: launch) holds data and it is empty or its own data leaves at the same edge; pipe_en_bus[i] = 1 exactly then |
| DW_lp_pipe_mgr | pipe_en_bus during init_n = 0 or rst_n = 0 | pipe_en_bus follows the stage-movement rule computed from the current state even though nothing loads (while an asynchronous rst_n is low, bit 0 = launch). It is never 1 for an empty source stage. "Exactly when stage i loads" holds while rst_n = init_n = 1; the formal properties check it only there. pipe_full and pipe_ovf are likewise computed during init_n = 0, when any launch is dropped anyway |
| DW_lp_pipe_mgr | pipe_full, pipe_ovf | combinational. pipe_full = a launch could not be taken now (every stage holds data and the output is not pushed); pipe_ovf = launch & pipe_full, and that launch is dropped |
| DW_lp_pipe_mgr | arrive, arrive_id, pipe_census | arrive = the output stage holds data; arrive_id = the launch_id it was launched with; pipe_census = number of stages holding data |
| DW_lp_pipe_mgr | rst_n, init_n | rst_n asynchronous, init_n synchronous, both active low; both empty the pipeline. IDs are cleared by rst_n only |
| DW_piped_mac | pipe_reg | the number of 1 bits (0–3) is the number of pipeline registers before the accumulator; which bit is set makes no functional difference |
| DW_piped_mac | accumulation | acc ← (clr_acc_n ? acc : 0) + a·b when an operation enters the accumulator stage. clr_acc_n travels with the operation (sampled with launch). tc = 1: a·b two's complement, sign-extended; sum mod 2^acc_width. acc holds between operations |
| DW_piped_mac | flow control | as DW_lp_pipe_mgr with `popcount(pipe_reg) + 1` stages, the accumulator being the output stage; pipe_census zero-extended to 3 bits |
| DW_piped_mac | no_pm = 1 | accept_n is ignored (read as 0): every result is pushed as it arrives, the pipeline never stalls, pipe_full = pipe_ovf = 0 |
| DW_piped_mac | rst_n, init_n | both also clear acc |
| DW_piped_mac | op_iso_mode | accepted and ignored |
| DW_lp_piped_\* | function | as the combinational block: DW02_mult (tc_mode), DW_div (tc_mode, rem_mode; div_by_0 = divide_by_0), DW_sqrt (tc_mode), DW02_prod_sum (tc_mode); DW_fp_mult, DW_fp_add, DW_fp_div (faithful_round), DW_fp_sum3 (arch_type) with their rnd/status conventions ([fp.md](fp.md)) |
| DW_lp_cntr_up_df, DW_lp_cntr_updn_df | counting | ld_n = 0 loads ld_count (synchronous, over enable); enable = 1 counts by 1 (updn: up_dn = 1 up, 0 down), wrapping mod 2^width; term_val never stops or reloads the count |
| DW_lp_cntr_up_df, DW_lp_cntr_updn_df | term_count_n | 0 when count == term_val. reg_trmcnt = 0: combinational compare; 1: a register loaded at each edge with the compare of the next count and the current term_val (1 after reset) |
| DW_lp_cntr_up_df, DW_lp_cntr_updn_df | rst_mode | 0 = asynchronous, 1 = synchronous rst_n, active low; count resets to 0 |
| DW_lp_fifo_1c_df | data path | first-word fall-through: data_out is the oldest word with no read latency, undefined while empty. A push when full is accepted only with a pop in the same cycle; a pop when empty is ignored. Storage is flip-flops; mem_mode, arch_type and ram_re_ext are accepted and ignored |
| DW_lp_fifo_1c_df | flags | word_cnt = n; empty, full, half_full (n ≥ (depth+1)/2) follow n. almost_empty (n ≤ ae_level) and almost_full (n ≥ depth − af_level with af_from_top = 1, n ≥ af_level with 0) are registers recomputed only at an edge where n changes or level_change = 1, from the next n and the level ports at that edge; otherwise they hold |
| DW_lp_fifo_1c_df | error, resets | error = push while full without a pop, or pop while empty; err_mode 0/1 latch it, 2 shows that cycle only (as DW_fifo_s1_df). rst_mode 0/1 = asynchronous/synchronous rst_n; init_n synchronous; both empty the FIFO (almost_empty = 1, almost_full = 0, error = 0) |
| DW_lp_piped_fp_\* | no_pm | 1 (the template default): accept_n is ignored, as for DW_piped_mac |
| DW_lp_piped_\* | pipeline | R = in_reg + (stages − 1) + out_reg registers managed as DW_lp_pipe_mgr with R stages; the result outputs are defined only while arrive = 1 (a don't-care in the checks otherwise) |
| DW_lp_piped_\* | R = 0 | combinational (with no_pm = 1, the DW_lp_piped_fp_\* default, accept_n reads as 0, so pipe_full = pipe_ovf = 0): arrive = launch, arrive_id = launch_id, push_out_n = ~(launch & ~accept_n); a launch that is not accepted is lost, so pipe_full = accept_n, pipe_ovf = launch & accept_n, pipe_census = 0 |
| DW_lp_piped_\* | rst_mode | 0 = asynchronous, 1 = synchronous rst_n, active low; there is no init_n |
| DW_lp_piped_\* | op_iso_mode | accepted and ignored |

## Verification

Regressed 2026-10-28 (results on each block's page). Every block has a reference model in `lp_ref.v`
(procedural backward scans over per-stage arrays). The MAC and
DW_lp_piped_\* models carry the *operands* through the stages and compute
at the output (the RTL computes first and registers the result): with
Verilog operators for the integer blocks, and with the same
combinational DW_fp_* block for DW_lp_piped_fp_\*, so those models check
the pipeline and flow control while the arithmetic is covered by that
block's own exact spec check. Manifest configurations cover 0 to 7
stages, both reset modes, every `pipe_reg` population count and
`no_pm`. Each block has planted-bug controls, and all elaborate cleanly
in Icarus, Verilator and circt-verilog.

## Not implemented

- `DW_lp_fifoctl_1c_df`: its RAM address ports are `log2(ram_depth)`
  bits, and `ram_depth` depends on `mem_mode` (the template's comment:
  depth 8, mem_mode 3 gives ram_depth 5, i.e. some words live in
  prefetch registers). The public material does not give the rule, so
  the port widths, and the RAM read timing, cannot be matched.
- See [compatibility.md](../compatibility.md) ("Not provided") for the rest.
