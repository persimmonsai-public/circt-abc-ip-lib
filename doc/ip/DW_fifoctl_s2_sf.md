# DW_fifoctl_s2_sf — dual-clock FIFO controller, static flags, Gray-coded pointers

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_fifoctl_s2_sf.v` |
| ChipWare | [CW_fifoctl_s2_sf](CW_fifoctl_s2_sf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fifoctl_s2_sf_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Controller for a FIFO of `depth` words whose external RAM is written on
`clk_push` and read asynchronously (for example `DW_ram_r_w_s_dff` clocked by
`clk_push`; `DW_fifo_s2_sf` is that combination). The push side and the pop
side each keep a pointer in their own clock domain, carry it to the other
domain as a Gray code through `push_sync`/`pop_sync` synchronizer flops, and
compute their own flags and word count from their own pointer and the other
side's synchronized pointer.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `depth` | 8 | number of words (any value, not only powers of two) |
| `push_ae_lvl` | 2 | `push_ae` when n_push <= `push_ae_lvl` |
| `push_af_lvl` | 2 | `push_af` when n_push >= `depth - push_af_lvl` |
| `pop_ae_lvl` | 2 | `pop_ae` when n_pop <= `pop_ae_lvl` |
| `pop_af_lvl` | 2 | `pop_af` when n_pop >= `depth - pop_af_lvl` |
| `err_mode` | 0 | 0: errors latched until reset; 1: that cycle only |
| `push_sync` | 2 | synchronizer flops carrying the pop pointer into `clk_push` (0 is treated as 1) |
| `pop_sync` | 2 | synchronizer flops carrying the push pointer into `clk_pop` (0 is treated as 1) |
| `rst_mode` | 0 | 0: `rst_n` asynchronous; 1: synchronous, each domain on its own clock |
| `tst_mode` | 0 | accepted and ignored (no lock-up latches) |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_push` | input | 1 | push-domain clock |
| `clk_pop` | input | 1 | pop-domain clock |
| `rst_n` | input | 1 | reset, active low, both domains |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `we_n` | output | 1 | RAM write enable, low in a cycle whose push is accepted |
| `push_empty` | output | 1 | n_push == 0 |
| `push_ae` | output | 1 | n_push <= `push_ae_lvl` |
| `push_hf` | output | 1 | n_push >= (`depth`+1)/2 |
| `push_af` | output | 1 | n_push >= `depth - push_af_lvl` |
| `push_full` | output | 1 | n_push == `depth` |
| `push_error` | output | 1 | push while `push_full` |
| `pop_empty` | output | 1 | n_pop == 0 |
| `pop_ae` | output | 1 | n_pop <= `pop_ae_lvl` |
| `pop_hf` | output | 1 | n_pop >= (`depth`+1)/2 |
| `pop_af` | output | 1 | n_pop >= `depth - pop_af_lvl` |
| `pop_full` | output | 1 | n_pop == `depth` |
| `pop_error` | output | 1 | pop while `pop_empty` |
| `wr_addr` | output | `(depth > 1) ? $clog2(depth) : 1` | RAM address of the next write |
| `rd_addr` | output | `(depth > 1) ? $clog2(depth) : 1` | RAM address of the oldest word |
| `push_word_count` | output | `$clog2(depth + 1)` | n_push |
| `pop_word_count` | output | `$clog2(depth + 1)` | n_pop |
| `test` | input | 1 | accepted and ignored |

## Behaviour
- Pointers count 0 .. 2·`depth`-1. Each crosses to the other domain as `gray(p + OFF) ^ gray(OFF)`, `OFF = 2^ceil(log2 depth) - depth`. The window [OFF, OFF + 2·depth) of the reflected Gray code is cyclic, so every pointer step, the wrap included, changes exactly one bit for any depth; the XOR makes the reset value 0 (library-defined; checked exhaustively by script for depth 2..39).
- Flags are combinational from the domain's own pointer and the other domain's synchronized pointer, with the static levels and thresholds of `DW_fifo_s1_sf` (library-defined).
- A push is accepted when `!push_full`, a pop when `!pop_empty`. There is no full-plus-pop exception across domains (library-defined).
- `push_error` = push while `push_full`; `pop_error` = pop while `pop_empty`. `err_mode 0` latches them until reset; `1` shows them for that cycle only (library-defined). Both are registered.
- Word counts are `$clog2(depth+1)` bits wide as in the DW template. (The chisel table gives `pop_word_count` as log2Ceil(depth) bits, which cannot hold `depth`; `CW_fifoctl_s2_sf` keeps the template width.)
- `rst_mode 1`: `rst_n` must stay low for at least one rising edge of **both** clocks; a shorter pulse resets one side only, and the pointers disagree until the next proper reset (library-defined).
- `tst_mode` and `test` are accepted and ignored; no scan lock-up latches are inserted (the flow cannot map latches).
- Zero-delay simulation: metastability is not modelled; synchronizer constraints (`dont_touch`, placement) are not applied by this flow.

## Implementation
- Per domain: a binary pointer register, a Gray-code register of the next pointer, and a `push_sync`/`pop_sync`-deep shift register for the other side's code; Gray-to-binary decode and offset removal give the synchronized pointer; counts are pointer differences modulo 2·`depth`.
- RAM addresses are the pointers folded into 0 .. `depth`-1.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_fifoctl_s2_sf_ref` in `tests/spec/mem_ref.v`, which uses unbounded integer push/pop totals through integer delay lines (no Gray code, no wrapping pointers). 40,000 steps per variant; two `x_variants`: half periods `clk_push`/`clk_pop` 5/7 ns and 7/3 ns with matching request biases; resets 16 steps long (`x_reset_len`); all twelve flags in `x_cover`.
- Netlist: synthesis on SKY130 HD and Nangate45 plus formal check (`PASS`) or 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| depth=8, push_ae_lvl=2, push_af_lvl=2, pop_ae_lvl=2, pop_af_lvl=2, err_mode=0, push_sync=2, pop_sync=2, rst_mode=0, tst_mode=0 | SIM_PASS | PASS / PASS | 117 / 1435.1 um^2 |
| depth=6, push_ae_lvl=1, push_af_lvl=2, pop_ae_lvl=2, pop_af_lvl=1, err_mode=1, push_sync=1, pop_sync=3, rst_mode=1, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 174 / 1554.0 um^2 |
| depth=13, push_ae_lvl=3, push_af_lvl=4, pop_ae_lvl=4, pop_af_lvl=3, err_mode=0, push_sync=3, pop_sync=2, rst_mode=0, tst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 247 / 2457.4 um^2 |

- Planted bugs in `DW_fifoctl_s2_sf.v` (`tests/controls.d/mem.yaml`), both caught by the spec check (`results/controls.md`):
  - Gray-window offset not removed from the synchronized pop pointer (`rp_s = re` instead of `re - OFF`), run through `DW_fifo_s2_sf` with depth=5;
  - push pointer taken from the first synchronizer stage instead of the last, run on `DW_fifoctl_s2_sf` depth=8.

## Example
```verilog
DW_fifoctl_s2_sf #(.depth(8), .push_ae_lvl(2), .push_af_lvl(2), .pop_ae_lvl(2),
                   .pop_af_lvl(2), .err_mode(0), .push_sync(2), .pop_sync(2),
                   .rst_mode(0), .tst_mode(0)) u0 (
  .clk_push(clk_push), .clk_pop(clk_pop), .rst_n(rst_n),
  .push_req_n(push_req_n), .pop_req_n(pop_req_n), .we_n(we_n),
  .push_empty(push_empty), .push_ae(push_ae), .push_hf(push_hf),
  .push_af(push_af), .push_full(push_full), .push_error(push_error),
  .pop_empty(pop_empty), .pop_ae(pop_ae), .pop_hf(pop_hf),
  .pop_af(pop_af), .pop_full(pop_full), .pop_error(pop_error),
  .wr_addr(wr_addr), .rd_addr(rd_addr),
  .push_word_count(push_word_count), .pop_word_count(pop_word_count),
  .test(1'b0));
```
