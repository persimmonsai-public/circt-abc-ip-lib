# DW_asymfifoctl_s1_df — single-clock asymmetric-width FIFO controller, dynamic flags

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_asymfifoctl_s1_df.v` plus `DW_fifoctl_s1_df` |
| ChipWare | [CW_asymfifoctl_s1_df](CW_asymfifoctl_s1_df.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_asymfifoctl_s1_df_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

[`DW_asymfifoctl_s1_sf`](DW_asymfifoctl_s1_sf.md) with dynamic flags: the
almost_empty / almost_full levels come from the `ae_level` and `af_thresh`
input ports (`(depth > 1) ? $clog2(depth) : 1` bits) instead of parameters, through
`DW_fifoctl_s1_df`. Everything else (pack / unpack, `flush_n`, `part_wd`,
`ram_full`, `byte_order`, errors, resets) is as `DW_asymfifoctl_s1_sf`. It
drives an external RAM of max(`data_in_width`, `data_out_width`)-bit words.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_in_width` | 8 | width of `data_in` |
| `data_out_width` | 16 | width of `data_out` |
| `depth` | 8 | number of RAM words |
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
| `ae_level` | input | `AW` | almost_empty level, in RAM words |
| `af_thresh` | input | `AW` | almost_full threshold, in RAM words |
| `we_n` | output | 1 | RAM write enable, active low |
| `empty` | output | 1 | no RAM word stored |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= `af_thresh` |
| `full` | output | 1 | the next push would be refused |
| `ram_full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `part_wd` | output | 1 | the staging register holds subwords (pack only) |
| `wr_data` | output | `W` | RAM write data |
| `wr_addr` | output | `AW` | RAM write address (next write slot) |
| `rd_addr` | output | `AW` | RAM read address (oldest word) |
| `data_out` | output | `data_out_width` | popped data |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the count of RAM words.

- `almost_empty = n <= ae_level` and `almost_full = n >= af_thresh`, from `AW`-bit input ports (as `DW_fifoctl_s1_df`), so the levels cannot exceed 2^`AW` - 1 (depth-1 for a power-of-two depth).
- Other flags, `ram_full`, word counting and `error` follow `DW_fifoctl_s1_sf`'s rules: empty n == 0, half_full n >= (depth+1)/2, `ram_full` n == depth. A RAM write that cannot be accepted (`ram_full` without a word pop in the same cycle) is refused and flagged as an error.
- Narrow input (pack): K pushes fill a staging register; the K-th push writes the word. `flush_n = 0` writes the partial word (empty subwords 0) when the staging register is not empty; a push in the same cycle becomes the first subword of the next word. `part_wd` = at least one subword staged. `full` = `ram_full` and K-1 subwords staged.
- Wide input (unpack): a push writes a whole word; `data_out` is the current subword of the oldest word; each pop advances one subword, the K-th pop releases the word. `full` = `ram_full`, `part_wd` = 0, `flush_n` ignored.
- `byte_order` 0: first subword in the most significant bits; 1: in the least significant bits.
- `err_mode` 0 and 1: latched until reset; 2: that cycle only. `rst_mode` 0 asynchronous, 1 synchronous. `diag_n` is ignored.

## Implementation

- Same RTL as `DW_asymfifoctl_s1_sf` with the word-level controller replaced by a `DW_fifoctl_s1_df` instance taking `ae_level` / `af_thresh` from the ports.
- A subword counter and a W-bit staging register (pack) or a subword selector on `rd_data` (unpack).

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_asymfifoctl_s1_df_ref` in `tests/spec/mem_ref.v`, random simulation with `ae_level` / `af_thresh` random each step, two request-bias variants. `wr_data` is a don't-care while `we_n` is high. Coverage: empty, full, ram_full, almost_empty, almost_full, error, we_n, and part_wd for pack configs.
- Manifest configurations (`tests/manifest.d/mem.yaml`):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_in_width=8, data_out_width=16, depth=8, err_mode=1, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 131 / 1213.7 um² |
| data_in_width=4, data_out_width=16, depth=5, err_mode=2, rst_mode=0, byte_order=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 141 / 1346.3 um² |
| data_in_width=16, data_out_width=4, depth=6, err_mode=0, rst_mode=1, byte_order=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 76 / 668.1 um² |

- Planted bugs (`tests/controls.d/mem.yaml`): "level ports swapped" in `DW_asymfifoctl_s1_df.v` (run on `DW_asymfifo_s1_df`); "almost_full threshold off by one" in `DW_fifoctl_s1_df.v` (run on `DW_fifo_s1_df`). The first is not yet run through `flow/controls.py`.

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_asymfifoctl_s1_df_props.v` (port level, from the contract), harness `tests/formal/mem/DW_asymfifoctl_s1_df_fv.v`, settings `tests/formal/mem/DW_asymfifoctl_s1_df.formal.yaml`.
- What they check: RAM-word count; empty/almost_empty/half_full/almost_full/ram_full against their thresholds (levels from the `ae_level` / `af_thresh` ports, free every cycle); `full` (pack: ram_full and K-1 subwords staged) and `part_wd`; error on a refused RAM write (ram_full without a word pop) or a pop while empty, latched or per-cycle by err_mode; `we_n` low exactly when a RAM write is accepted; pack: one arbitrary pushed subword (or an unfilled subword of a flushed word, which must be 0) is tracked through the staging register into `wr_data` at its byte_order position; unpack: `wr_data` = `data_in`, `data_out` = the current subword of `rd_data` per byte_order; the tracked word's RAM slot (`wr_addr` at its write, in range) is not overwritten while stored and `rd_addr` points at it when it is the oldest. `rd_data` is a free input (any RAM content).
- Configurations: the three manifest configurations (pack K = 2, 4; unpack K = 4; err_mode 0, 1, 2; rst_mode 0, 1; depths 8, 5, 6) plus unpack {6, 2, depth 7, byte_order 1} and equal widths {3, 3, depth 3}.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_asymfifoctl_s1_df`, 17 s for all five): PROVEN (abc pdr) and COVERED at all five.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2 added in `tests/controls.d/formal_fifo2.yaml`: unpack ignoring byte_order, `part_wd` only with K-1 subwords staged — both caught. (The existing mem.yaml bug in this file runs on `DW_asymfifo_s1_df`.)
- Contract gap noted in the property file: what a push does in the cycle of a refused flush (ram_full, no pop) is not stated; the properties read it as "no effect besides the error", which the RTL does.

## Example

```verilog
DW_asymfifoctl_s1_df #(.data_in_width(8), .data_out_width(16), .depth(8),
                       .err_mode(1), .rst_mode(1), .byte_order(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
  .pop_req_n(pop_req_n), .diag_n(1'b1), .data_in(data_in), .rd_data(rd_data),
  .ae_level(ae_level), .af_thresh(af_thresh),
  .we_n(we_n), .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
  .part_wd(part_wd), .wr_data(wr_data), .wr_addr(wr_addr), .rd_addr(rd_addr),
  .data_out(data_out));
```
