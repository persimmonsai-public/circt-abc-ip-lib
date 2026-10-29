# DW_asymfifo_s1_sf — single-clock asymmetric-width FIFO with static flags and FF memory

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_asymfifo_s1_sf.v` plus `DW_asymfifoctl_s1_sf`, `DW_fifoctl_s1_sf`, `DW_ram_r_w_s_dff` |
| ChipWare | [CW_asymfifo_s1_sf](CW_asymfifo_s1_sf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_asymfifo_s1_sf_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Synchronous (single-clock) FIFO with static flags, different input and output
widths and a flip-flop memory: [`DW_asymfifoctl_s1_sf`](DW_asymfifoctl_s1_sf.md)
driving a `DW_ram_r_w_s_dff` of max(`data_in_width`, `data_out_width`)-bit
words. A narrow input is packed K subwords per RAM word; a wide input is
unpacked K subwords per pop. `data_out` is valid when `!empty`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 8 | width of `data_in` |
| `data_out_width` | 16 | width of `data_out` |
| `depth` | 8 | number of RAM words |
| `ae_level` | 4 | almost_empty level, in RAM words |
| `af_level` | 4 | almost_full level, in RAM words |
| `err_mode` | 1 | 0, 1: error latched until reset; 2: that cycle only |
| `rst_mode` | 1 | 0: asynchronous reset; 1: synchronous; the memory is reset too |
| `byte_order` | 0 | 0: first subword in the most significant bits; 1: in the least significant bits |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `flush_n` | input | 1 | flush a partial word, active low (pack only) |
| `pop_req_n` | input | 1 | pop request, active low |
| `diag_n` | input | 1 | accepted and ignored (tie high) |
| `data_in` | input | `data_in_width` | pushed data |
| `empty` | output | 1 | no RAM word stored |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= depth - `af_level` |
| `full` | output | 1 | the next push would be refused |
| `ram_full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `part_wd` | output | 1 | the staging register holds subwords (pack only) |
| `data_out` | output | `data_out_width` | popped data; valid when `!empty` |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the count of RAM words.

- Flags, `ram_full`, word counting and `error` follow `DW_fifoctl_s1_sf`'s rules, counted in RAM words. A RAM write that cannot be accepted (`ram_full` without a word pop in the same cycle) is refused and flagged as an error.
- Narrow input (pack): K pushes fill a staging register, the K-th push writes the word. `flush_n = 0` writes the partial word (empty subwords 0) when the staging register is not empty; a push in the same cycle becomes the first subword of the next word. `part_wd` = at least one subword staged. `full` = `ram_full` and K-1 subwords staged.
- Wide input (unpack): a push writes a whole word; `data_out` is the current subword of the oldest word, each pop advances one subword and the K-th pop releases the word. `full` = `ram_full`, `part_wd` = 0, `flush_n` ignored.
- `byte_order` 0: first subword in the most significant bits (as the chisel-chipware table describes); 1: least significant bits.
- `err_mode` 0 and 1: latched; 2: that cycle only.
- `rst_mode` 0 asynchronous, 1 synchronous; the memory is reset too.
- `data_out` while empty: not specified (a don't-care in the checks).
- `diag_n` is accepted and ignored.

## Implementation

- `DW_asymfifoctl_s1_sf` (which wraps `DW_fifoctl_s1_sf`) driving a `DW_ram_r_w_s_dff` of W = max(`data_in_width`, `data_out_width`) bits and `depth` words, `cs_n` tied low.
- RAM: synchronous write on `clk`, asynchronous read.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_asymfifo_s1_sf_ref` in `tests/spec/mem_ref.v`, random simulation, two request-bias variants (`flush_n` 0.9; `flush_n` 0.97 with `pop_req_n` 0.85). `data_out` is a don't-care while `empty`. Coverage: empty, full, ram_full, almost_empty, almost_full, half_full, error, and part_wd for pack configs.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, data_out_width=16, depth=8, ae_level=4, af_level=4, err_mode=1, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 465 / 5545.3 um^2 |
| data_in_width=4, data_out_width=12, depth=5, ae_level=1, af_level=2, err_mode=2, rst_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 272 / 3589.7 um^2 |
| data_in_width=16, data_out_width=8, depth=6, ae_level=2, af_level=1, err_mode=0, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 320 / 3878.7 um^2 |
| data_in_width=16, data_out_width=4, depth=4, ae_level=1, af_level=1, err_mode=1, rst_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 232 / 3193.1 um^2 |
| data_in_width=8, data_out_width=8, depth=4, ae_level=1, af_level=1, err_mode=2, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 127 / 1570.3 um^2 |

- Fill/empty evidence (family page, fewest steps with the reference output at 1): empty 30, full 3875, ram_full 7080, almost_empty 90, almost_full 13234, half_full 13234, error 8493, part_wd 24515.
- Planted bugs (`tests/controls.d/mem.yaml`): "flush with an empty staging register writes an all-zero word" in `DW_asymfifoctl_s1_sf.v`, run on data_in_width=4, data_out_width=12, depth=5 — caught (spec FAIL).

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_asymfifo_s1_sf_props.v` (port level, from the contract), harness `tests/formal/mem/DW_asymfifo_s1_sf_fv.v`, settings `tests/formal/mem/DW_asymfifo_s1_sf.formal.yaml`.
- What they check: RAM-word count; empty/almost_empty/half_full/almost_full/ram_full against their thresholds; `full` (pack: ram_full and K-1 subwords staged) and `part_wd`; error on a refused RAM write (ram_full without a word pop) or a pop while empty, latched or per-cycle by err_mode; data integrity and FIFO order: one arbitrary pushed subword (or an unfilled subword of a flushed word, which must read 0) is tracked through the staging register and the RAM and must appear at its byte_order position of `data_out` when its word is the oldest; unpack: one arbitrary pushed word is tracked and `data_out` must show its current subword, in byte_order order.
- Configurations: the five manifest configurations (pack K = 2, 3; unpack K = 2, 4; equal widths; both byte_orders; err_mode 0, 1, 2; rst_mode 0, 1; depths 8, 5, 6, 4), at their manifest widths.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_asymfifo_s1_sf`, 78 s for all five): PROVEN (abc pdr) and COVERED at all five.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: the existing "flush with an empty staging register writes an all-zero word" (mem.yaml), and 2 added in `tests/controls.d/formal_fifo2.yaml`: the unpack subword counter advancing on a pop while empty, the K-th pushed subword not written with its word — all caught.
- Contract gap noted in the property file: what a push does in the cycle of a refused flush (ram_full, no pop) is not stated; the properties read it as "no effect besides the error", which the RTL does.

## Example

```verilog
DW_asymfifo_s1_sf #(.data_in_width(8), .data_out_width(16), .depth(8),
                    .ae_level(4), .af_level(4), .err_mode(1), .rst_mode(1),
                    .byte_order(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
  .pop_req_n(pop_req_n), .diag_n(1'b1), .data_in(data_in),
  .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
  .part_wd(part_wd), .data_out(data_out));
```
