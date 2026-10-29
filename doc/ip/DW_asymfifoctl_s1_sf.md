# DW_asymfifoctl_s1_sf — single-clock asymmetric-width FIFO controller, static flags

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_asymfifoctl_s1_sf.v` plus `DW_fifoctl_s1_sf` |
| ChipWare | [CW_asymfifoctl_s1_sf](CW_asymfifoctl_s1_sf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_asymfifoctl_s1_sf_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Synchronous (single-clock) FIFO controller with static flags whose `data_in`
and `data_out` have different widths. It drives an external RAM of
max(`data_in_width`, `data_out_width`)-bit words with a synchronous write and
an asynchronous read (e.g. `DW_ram_r_w_s_dff`). One width must be an integer
multiple K of the other. A narrow input is packed K subwords per RAM word; a
wide input is unpacked K subwords per pop.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 8 | width of `data_in` |
| `data_out_width` | 16 | width of `data_out` |
| `depth` | 8 | number of RAM words |
| `ae_level` | 4 | almost_empty level, in RAM words (as `DW_fifoctl_s1_sf`) |
| `af_level` | 4 | almost_full level, in RAM words (as `DW_fifoctl_s1_sf`) |
| `err_mode` | 1 | 0, 1: error latched until reset; 2: that cycle only |
| `rst_mode` | 1 | 0: asynchronous reset; 1: synchronous |
| `byte_order` | 0 | 0: first subword in the most significant bits; 1: in the least significant bits |

## Ports

`W` = `(data_in_width > data_out_width) ? data_in_width : data_out_width`, `AW` = `(depth > 1) ? $clog2(depth) : 1` (the RTL writes these expressions out in full).

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `flush_n` | input | 1 | flush a partial word, active low (pack only) |
| `pop_req_n` | input | 1 | pop request, active low |
| `diag_n` | input | 1 | ignored (tie high) |
| `data_in` | input | `data_in_width` | pushed data |
| `rd_data` | input | `W` | RAM read data (word at `rd_addr`) |
| `we_n` | output | 1 | RAM write enable, active low |
| `empty` | output | 1 | no RAM word stored |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= depth - `af_level` |
| `full` | output | 1 | the next push would be refused (see Behaviour) |
| `ram_full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `part_wd` | output | 1 | the staging register holds subwords (pack only) |
| `wr_data` | output | `W` | RAM write data |
| `wr_addr` | output | `AW` | RAM write address (next write slot) |
| `rd_addr` | output | `AW` | RAM read address (oldest word) |
| `data_out` | output | `data_out_width` | popped data |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the count of RAM words.

- Flags, `ram_full`, word counting and `error` follow `DW_fifoctl_s1_sf`'s rules, counted in RAM words: empty n == 0, almost_empty n <= `ae_level`, half_full n >= (depth+1)/2, almost_full n >= depth - `af_level`, `ram_full` n == depth.
- A RAM write that cannot be accepted (`ram_full` without a word pop in the same cycle) is refused and flagged as an error, like a pop while empty.
- Narrow input (pack): K pushes fill a staging register; the K-th push writes the word. `flush_n = 0` writes the partial word (empty subwords 0) when the staging register is not empty; a push in the same cycle becomes the first subword of the next word. `part_wd` = at least one subword staged. `full` = `ram_full` and K-1 subwords staged (the next push would be refused).
- Wide input (unpack): a push writes a whole word. `data_out` is the current subword of the oldest word; each pop advances one subword, and the K-th pop releases the word. `full` = `ram_full`, `part_wd` = 0, `flush_n` is ignored.
- Equal widths: plain `DW_fifoctl_s1_sf` behaviour.
- `byte_order` 0 puts the first subword in the most significant bits (as the chisel-chipware table describes); 1 in the least significant bits.
- `err_mode` 0 and 1: error latched until reset; 2: that cycle only.
- `rst_mode` 0 asynchronous, 1 synchronous. `diag_n` is ignored.
- `data_out` is combinational from `rd_data`: the selected subword when unpacking, otherwise `rd_data` itself. It is only meaningful while not empty (`DW_asymfifo_s1_sf`'s check treats it as a don't-care while `empty`).

## Implementation

- A `DW_fifoctl_s1_sf` instance does the RAM-word bookkeeping; word-level push/pop requests are derived from the subword state.
- A subword counter and a W-bit staging register (pack) or a subword selector on `rd_data` (unpack).

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_asymfifoctl_s1_sf_ref` in `tests/spec/mem_ref.v`, random simulation, two request-bias variants (`flush_n` 0.9; `flush_n` 0.97 with `pop_req_n` 0.85). `wr_data` is a don't-care while `we_n` is high. Coverage: empty, full, ram_full, almost_empty, almost_full, error, we_n, and part_wd for pack configs.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, data_out_width=16, depth=8, ae_level=4, af_level=4, err_mode=1, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 117 / 1146.1 um^2 |
| data_in_width=4, data_out_width=16, depth=5, ae_level=1, af_level=2, err_mode=2, rst_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 127 / 1297.5 um^2 |
| data_in_width=16, data_out_width=4, depth=6, ae_level=2, af_level=1, err_mode=0, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 62 / 636.9 um^2 |
| data_in_width=12, data_out_width=4, depth=4, ae_level=1, af_level=1, err_mode=1, rst_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 51 / 523.0 um^2 |

- Fill/empty evidence (family page, steps with the reference output at 1, fewest over configs): empty 40, full 620, ram_full 2074, almost_empty 120, almost_full 8087, error 7380, we_n 31169, part_wd 23560.
- Planted bugs (`tests/controls.d/mem.yaml`): "flush with an empty staging register writes an all-zero word" in `DW_asymfifoctl_s1_sf.v` (run on `DW_asymfifo_s1_sf`) — caught (spec FAIL).

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_asymfifoctl_s1_sf_props.v` (port level, from the contract), harness `tests/formal/mem/DW_asymfifoctl_s1_sf_fv.v`, settings `tests/formal/mem/DW_asymfifoctl_s1_sf.formal.yaml`.
- What they check: RAM-word count; empty/almost_empty/half_full/almost_full/ram_full against their thresholds; `full` (pack: ram_full and K-1 subwords staged) and `part_wd`; error on a refused RAM write (ram_full without a word pop) or a pop while empty, latched or per-cycle by err_mode; `we_n` low exactly when a RAM write is accepted; pack: one arbitrary pushed subword (or an unfilled subword of a flushed word, which must be 0) is tracked through the staging register into `wr_data` at its byte_order position; unpack: `wr_data` = `data_in`, `data_out` = the current subword of `rd_data` per byte_order; the tracked word's RAM slot (`wr_addr` at its write, in range) is not overwritten while stored and `rd_addr` points at it when it is the oldest. `rd_data` is a free input (any RAM content).
- Configurations: the four manifest configurations (pack K = 2, 4; unpack K = 4, 3; both byte_orders; err_mode 0, 1, 2; rst_mode 0, 1; depths 8, 5, 6, 4) plus equal widths {3, 3, depth 3, err_mode 2, rst_mode 1}.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_asymfifoctl_s1_sf`, 13 s for all five): PROVEN (abc pdr) and COVERED at all five.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3 added in `tests/controls.d/formal_fifo2.yaml`: pack `full` ignoring the staging register, unpack releasing the RAM word on every subword pop, a push in a flush cycle losing its data — all caught. (The existing mem.yaml bug in this file runs on `DW_asymfifo_s1_sf`.)
- Contract gap noted in the property file: what a push does in the cycle of a refused flush (ram_full, no pop) is not stated; the properties read it as "no effect besides the error", which the RTL does.

## Example

```verilog
DW_asymfifoctl_s1_sf #(.data_in_width(8), .data_out_width(16), .depth(8),
                       .ae_level(4), .af_level(4), .err_mode(1), .rst_mode(1),
                       .byte_order(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
  .pop_req_n(pop_req_n), .diag_n(1'b1), .data_in(data_in), .rd_data(rd_data),
  .we_n(we_n), .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
  .part_wd(part_wd), .wr_data(wr_data), .wr_addr(wr_addr), .rd_addr(rd_addr),
  .data_out(data_out));
```
