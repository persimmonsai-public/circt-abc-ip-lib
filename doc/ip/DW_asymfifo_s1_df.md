# DW_asymfifo_s1_df — single-clock asymmetric-width FIFO with dynamic flags and FF memory

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_asymfifo_s1_df.v` plus `DW_asymfifoctl_s1_df`, `DW_fifoctl_s1_df`, `DW_ram_r_w_s_dff` |
| ChipWare | [CW_asymfifo_s1_df](CW_asymfifo_s1_df.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_asymfifo_s1_df_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

Synchronous (single-clock) FIFO with dynamic flags, different input and
output widths and a flip-flop memory: [`DW_asymfifoctl_s1_df`](DW_asymfifoctl_s1_df.md)
driving a `DW_ram_r_w_s_dff` of max(`data_in_width`, `data_out_width`)-bit
words. It is [`DW_asymfifo_s1_sf`](DW_asymfifo_s1_sf.md) with the
almost_empty / almost_full levels taken from the `ae_level` / `af_thresh`
ports. `data_out` is valid when `!empty`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 8 | width of `data_in` |
| `data_out_width` | 16 | width of `data_out` |
| `depth` | 8 | number of RAM words |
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
| `ae_level` | input | `(depth > 1) ? $clog2(depth) : 1` | almost_empty level, in RAM words |
| `af_thresh` | input | `(depth > 1) ? $clog2(depth) : 1` | almost_full threshold, in RAM words |
| `empty` | output | 1 | no RAM word stored |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= `af_thresh` |
| `full` | output | 1 | the next push would be refused |
| `ram_full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `part_wd` | output | 1 | the staging register holds subwords (pack only) |
| `data_out` | output | `data_out_width` | popped data; valid when `!empty` |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the count of RAM words.

- `almost_empty = n <= ae_level`, `almost_full = n >= af_thresh`; both levels are `AW`-bit ports (`AW` = `(depth > 1) ? $clog2(depth) : 1`), so they cannot exceed 2^`AW` - 1 (depth-1 for a power-of-two depth).
- Everything else as [`DW_asymfifo_s1_sf`](DW_asymfifo_s1_sf.md): `DW_fifoctl_s1_sf` counting rules in RAM words; refused RAM writes flagged as errors; pack (staging, `flush_n`, `part_wd`, `full` = `ram_full` and K-1 staged) and unpack (subword pops, `full` = `ram_full`, `part_wd` = 0, `flush_n` ignored); `byte_order` 0 MSB first, 1 LSB first.
- `err_mode` 0 and 1: latched; 2: that cycle only.
- `rst_mode` 0 asynchronous, 1 synchronous; the memory is reset too.
- `data_out` while empty: not specified (a don't-care in the checks). `diag_n` is ignored.

## Implementation

- `DW_asymfifoctl_s1_df` (which wraps `DW_fifoctl_s1_df`) driving a `DW_ram_r_w_s_dff` of W = max(`data_in_width`, `data_out_width`) bits and `depth` words, `cs_n` tied low.
- RAM: synchronous write on `clk`, asynchronous read.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_asymfifo_s1_df_ref` in `tests/spec/mem_ref.v`, random simulation with the level ports random each step, two request-bias variants. `data_out` is a don't-care while `empty`. Coverage: empty, full, ram_full, almost_empty, almost_full, half_full, error, and part_wd for pack configs.
- Manifest configurations (`tests/manifest.d/mem.yaml`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, data_out_width=16, depth=8, err_mode=1, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 479 / 5594.1 um² |
| data_in_width=16, data_out_width=8, depth=6, err_mode=0, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 335 / 3952.5 um² |
| data_in_width=4, data_out_width=12, depth=4, err_mode=2, rst_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 240 / 3080.5 um² |

- Planted bugs (`tests/controls.d/mem.yaml`): "level ports swapped" in `DW_asymfifoctl_s1_df.v`, run on data_in_width=8, data_out_width=16, depth=8 (not yet run through `flow/controls.py`). The `DW_fifoctl_s1_df.v` bug "almost_full threshold off by one" (run on `DW_fifo_s1_df`) also touches a file this block uses.

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_asymfifo_s1_df_props.v` (port level, from the contract), harness `tests/formal/mem/DW_asymfifo_s1_df_fv.v`, settings `tests/formal/mem/DW_asymfifo_s1_df.formal.yaml`.
- What they check: RAM-word count; empty/almost_empty/half_full/almost_full/ram_full against their thresholds (levels from the `ae_level` / `af_thresh` ports, free every cycle); `full` (pack: ram_full and K-1 subwords staged) and `part_wd`; error on a refused RAM write (ram_full without a word pop) or a pop while empty, latched or per-cycle by err_mode; data integrity and FIFO order: one arbitrary pushed subword (or an unfilled subword of a flushed word, which must read 0) is tracked through the staging register and the RAM and must appear at its byte_order position of `data_out` when its word is the oldest; unpack: one arbitrary pushed word is tracked and `data_out` must show its current subword, in byte_order order.
- Configurations: the three manifest configurations (pack K = 2, 3; unpack K = 2; err_mode 0, 1, 2; rst_mode 0, 1; depths 8, 6, 4) plus unpack {6, 2, depth 5, byte_order 1} and equal widths {3, 3, depth 3}.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_asymfifo_s1_df`, 62 s for all five): PROVEN (abc pdr) and COVERED at all five.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: the existing "level ports swapped" (mem.yaml), and 2 added in `tests/controls.d/formal_fifo2.yaml`: `flush_n` never writing the partial word, pack placing subwords in reverse order — all caught.
- Contract gap noted in the property file: what a push does in the cycle of a refused flush (ram_full, no pop) is not stated; the properties read it as "no effect besides the error", which the RTL does.

## Example

```verilog
DW_asymfifo_s1_df #(.data_in_width(8), .data_out_width(16), .depth(8),
                    .err_mode(1), .rst_mode(1), .byte_order(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
  .pop_req_n(pop_req_n), .diag_n(1'b1), .data_in(data_in),
  .ae_level(ae_level), .af_thresh(af_thresh),
  .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
  .part_wd(part_wd), .data_out(data_out));
```
