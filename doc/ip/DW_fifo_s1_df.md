# DW_fifo_s1_df — single-clock FIFO with dynamic flags and FF memory

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_fifo_s1_df.v` plus `DW_fifoctl_s1_df`, `DW_ram_r_w_s_dff` |
| ChipWare | [CW_fifo_s1_df](CW_fifo_s1_df.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fifo_s1_df_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Synchronous (single-clock) FIFO with dynamic flags and a flip-flop memory:
[`DW_fifoctl_s1_df`](DW_fifoctl_s1_df.md) driving a `DW_ram_r_w_s_dff`. The
almost-empty level and almost-full threshold come from input ports.
`data_out` is the oldest word, valid when `!empty`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `depth` | 4 | number of words |
| `err_mode` | 0 | 0, 1: error latched until reset; 2: that cycle only |
| `rst_mode` | 0 | 0: async reset incl. memory; 1: sync incl. memory; 2: async, memory not reset; 3: sync, memory not reset |

## Ports

`AW` = `(depth > 1) ? $clog2(depth) : 1` (the RTL writes the expression out in full).

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `diag_n` | input | 1 | accepted and ignored (tie high) |
| `ae_level` | input | `AW` | almost_empty level |
| `af_thresh` | input | `AW` | almost_full threshold |
| `data_in` | input | `width` | pushed data |
| `empty` | output | 1 | n == 0 |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= `af_thresh` |
| `full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `data_out` | output | `width` | oldest word; valid when `!empty` |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the word count.

- Push/pop rules, flags and error as `DW_fifoctl_s1_df`: a push is accepted when not full, or when full with a pop in the same cycle; a pop when empty is ignored.
- `almost_empty = n <= ae_level`, `almost_full = n >= af_thresh`; both ports are `AW` bits wide, so they cannot exceed 2^`AW` - 1 (depth-1 for a power-of-two depth).
- `error` = push while full without a pop, or pop while empty; `err_mode` 0 and 1 latched, 2 that cycle only.
- `rst_mode` 0..3 works as in `DW_fifo_s1_sf`: 0 async incl. memory, 1 sync incl. memory, 2 async with memory not reset, 3 sync with memory not reset.
- `data_out` while empty: not specified (a don't-care in the checks).
- `diag_n` is accepted and ignored.

## Implementation

- `DW_fifoctl_s1_df` (`rst_mode % 2`) driving a `DW_ram_r_w_s_dff` (`data_width = width`, `rst_mode % 2`, `cs_n` tied low); the RAM reset is tied inactive for `rst_mode` 2 and 3.
- RAM: synchronous write on `clk`, asynchronous read at `rd_addr`.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_fifo_s1_df_ref` in `tests/spec/mem_ref.v`, random simulation, `diag_n` tied high, `data_out` don't-care while `empty`, random reset pulses. Coverage (fewest steps at 1): empty 1295, full 410, almost_empty 9336, almost_full 8453, half_full 5612, error 1230.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, depth=4, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 119 / 1804.2 um^2 |
| width=16, depth=7, err_mode=2, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 388 / 4443.0 um^2 |
| width=8, depth=16, err_mode=1, rst_mode=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 446 / 6135.9 um^2 |
| width=4, depth=5, err_mode=0, rst_mode=3 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 148 / 1270.0 um^2 |

- Planted bugs (`tests/controls.d/mem.yaml`): "almost_full threshold off by one" in `DW_fifoctl_s1_df.v`, run on this block (width=8, depth=4) — caught (spec FAIL).

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_fifo_s1_df_props.v` (port level, from the contract), harness `tests/formal/mem/DW_fifo_s1_df_fv.v`, settings `tests/formal/mem/DW_fifo_s1_df.formal.yaml`.
- What they check: word count; empty/full/half_full, and `almost_empty = n <= ae_level`, `almost_full = n >= af_thresh` for every value of the level ports; error (push while full without pop, pop while empty), latched or per-cycle by err_mode; data integrity and FIFO order (one arbitrary pushed word is tracked to the head). Whether the memory is reset (rst_mode 0/1 vs 2/3) is not visible at the ports, since `data_out` is a don't-care while empty.
- Configurations: {8, 4, 0, 0}, {2, 7, 2, 1}, {2, 16, 1, 2}, {4, 5, 0, 3} (width, depth, err_mode, rst_mode): the manifest ones with the 16- and 8-bit widths at depth 7 / 16 narrowed to 2; data width does not matter to the tracked-word proof.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_fifo_s1_df`): PROVEN (abc pdr, no helper invariants) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 4: almost_full off by one (`tests/controls.d/mem.yaml`); read pointer wrapping one slot late at depth 5, RAM written every cycle, half_full threshold rounded down at depth 5 (`tests/controls.d/formal_fifo1.yaml`) — all caught.

## Example

```verilog
DW_fifo_s1_df #(.width(8), .depth(4), .err_mode(0), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
  .diag_n(1'b1), .ae_level(ae_level), .af_thresh(af_thresh), .data_in(data_in),
  .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .error(error), .data_out(data_out));
```
