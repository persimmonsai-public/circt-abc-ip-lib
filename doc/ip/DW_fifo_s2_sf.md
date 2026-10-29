# DW_fifo_s2_sf — dual-clock FIFO with static flags and FF memory

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_fifo_s2_sf.v` plus `DW_fifoctl_s2_sf`, `DW_ram_r_w_s_dff` |
| ChipWare | [CW_fifo_s2_sf](CW_fifo_s2_sf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fifo_s2_sf_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Dual-clock FIFO with static flags and a flip-flop memory: `DW_fifoctl_s2_sf`
driving a `DW_ram_r_w_s_dff` written on `clk_push`. Push and pop pointers
cross between the domains as offset Gray codes through synchronizer flops;
each side computes its own flags. `data_out` is the oldest word, valid when
`!pop_empty`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `depth` | 8 | number of words (any value, not only powers of two) |
| `push_ae_lvl` | 2 | push side: push_ae when n <= `push_ae_lvl` |
| `push_af_lvl` | 2 | push side: push_af when n >= depth - `push_af_lvl` |
| `pop_ae_lvl` | 2 | pop side almost-empty level |
| `pop_af_lvl` | 2 | pop side almost-full level |
| `err_mode` | 0 | 0: errors latched until reset; 1: that cycle only |
| `push_sync` | 2 | synchronizer flops carrying the pop pointer into `clk_push` |
| `pop_sync` | 2 | synchronizer flops carrying the push pointer into `clk_pop` |
| `rst_mode` | 0 | 0: async reset incl. memory; 1: sync incl. memory; 2: async, memory not reset; 3: sync, memory not reset |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk_push` | input | 1 | push-side clock (also the RAM write clock) |
| `clk_pop` | input | 1 | pop-side clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `data_in` | input | `width` | pushed data |
| `push_empty` | output | 1 | push side: n == 0 |
| `push_ae` | output | 1 | push side: n <= `push_ae_lvl` |
| `push_hf` | output | 1 | push side: n >= (depth+1)/2 |
| `push_af` | output | 1 | push side: n >= depth - `push_af_lvl` |
| `push_full` | output | 1 | push side: n == depth |
| `push_error` | output | 1 | push while `push_full` |
| `pop_empty` | output | 1 | pop side: n == 0 |
| `pop_ae` | output | 1 | pop side almost empty (`pop_ae_lvl`) |
| `pop_hf` | output | 1 | pop side half full |
| `pop_af` | output | 1 | pop side almost full (`pop_af_lvl`) |
| `pop_full` | output | 1 | pop side: n == depth |
| `pop_error` | output | 1 | pop while `pop_empty` |
| `data_out` | output | `width` | oldest word; valid when `!pop_empty` |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down).

- Pointers count 0 .. 2·depth-1 and cross to the other domain as `gray(p + OFF) ^ gray(OFF)`, `OFF = 2^ceil(log2 depth) - depth`, so every pointer step (including the wrap) changes exactly one bit for any depth; the reset value is 0.
- `push_sync` / `pop_sync` = number of synchronizer flops (N >= 1; 0 is treated as 1 per the family page; the controller header says 1..4).
- Each domain computes its flags combinationally from its own pointer and the other domain's synchronized pointer, with the static levels and thresholds of `DW_fifo_s1_sf`.
- A push is accepted when `!push_full`, a pop when `!pop_empty`. There is no full-plus-pop exception across domains.
- `push_error` = push while `push_full`; `pop_error` = pop while `pop_empty`. `err_mode 0` latches them until reset; `1` shows them for that cycle only.
- `rst_mode` 1 and 3 reset each domain synchronously on its own clock (the memory on `clk_push`); `rst_n` must then stay low for at least one rising edge of both clocks, or the two pointers disagree until the next proper reset. `rst_mode` 2 and 3 do not reset the memory.
- The memory is written on `clk_push` and read asynchronously. `data_out` while `pop_empty`: not specified (a don't-care in the checks).
- No scan lock-up latches are inserted (the controller's `tst_mode` is tied to 0 and `test` to 0 inside).
- Simulation is zero-delay; metastability is not modelled.

## Implementation

- `DW_fifoctl_s2_sf` (`rst_mode % 2`, `tst_mode = 0`) driving a `DW_ram_r_w_s_dff` clocked by `clk_push` (`rst_mode % 2`, `cs_n` tied low); the RAM reset is tied inactive for `rst_mode` 2 and 3.
- The controller's `push_word_count` / `pop_word_count` outputs are left internal.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_fifo_s2_sf_ref` in `tests/spec/mem_ref.v` (unbounded integer push/pop totals through integer delay lines, no Gray code), 40,000 steps per variant, clock half periods `clk_push`/`clk_pop` 5/7 and 7/3 ns with matching request biases, 16-step resets. Coverage (fewest steps at 1): push_empty 542, push_full 2996, push_error 6364, pop_empty 3566, pop_full 336, pop_error 5058, pop_ae 22198, push_af 27488.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, depth=8, push_ae_lvl=2, push_af_lvl=2, pop_ae_lvl=2, pop_af_lvl=2, err_mode=0, push_sync=2, pop_sync=2, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 310 / 4169.0 um^2 |
| width=16, depth=5, push_ae_lvl=1, push_af_lvl=1, pop_ae_lvl=2, pop_af_lvl=1, err_mode=1, push_sync=1, pop_sync=3, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 452 / 4518.1 um^2 |
| width=8, depth=16, push_ae_lvl=3, push_af_lvl=4, pop_ae_lvl=4, pop_af_lvl=3, err_mode=0, push_sync=3, pop_sync=2, rst_mode=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 514 / 7313.3 um^2 |
| width=4, depth=4, push_ae_lvl=1, push_af_lvl=1, pop_ae_lvl=1, pop_af_lvl=1, err_mode=1, push_sync=2, pop_sync=1, rst_mode=3 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 163 / 1562.7 um^2 |

- Planted bugs (`tests/controls.d/mem.yaml`), both in `DW_fifoctl_s2_sf.v`: "Gray-window offset not removed from the synchronized pop pointer (non-power-of-2 depth)", run on this block (width=16, depth=5) — caught (spec FAIL); "push pointer taken from the first synchronizer stage instead of the last", run on `DW_fifoctl_s2_sf` — caught.

## Example

```verilog
DW_fifo_s2_sf #(.width(8), .depth(8), .push_ae_lvl(2), .push_af_lvl(2),
                .pop_ae_lvl(2), .pop_af_lvl(2), .err_mode(0), .push_sync(2),
                .pop_sync(2), .rst_mode(0)) u0 (
  .clk_push(clk_push), .clk_pop(clk_pop), .rst_n(rst_n),
  .push_req_n(push_req_n), .pop_req_n(pop_req_n), .data_in(data_in),
  .push_empty(push_empty), .push_ae(push_ae), .push_hf(push_hf), .push_af(push_af),
  .push_full(push_full), .push_error(push_error),
  .pop_empty(pop_empty), .pop_ae(pop_ae), .pop_hf(pop_hf), .pop_af(pop_af),
  .pop_full(pop_full), .pop_error(pop_error), .data_out(data_out));
```
