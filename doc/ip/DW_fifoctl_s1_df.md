# DW_fifoctl_s1_df — single-clock FIFO controller with dynamic flags

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_fifoctl_s1_df.v` |
| ChipWare | [CW_fifoctl_s1_df](CW_fifoctl_s1_df.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fifoctl_s1_df_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Synchronous (single-clock) FIFO controller with dynamic flags for an external
RAM with a synchronous write port and an asynchronous read port (e.g.
`DW_ram_r_w_s_dff`). It is [`DW_fifoctl_s1_sf`](DW_fifoctl_s1_sf.md) with the
almost-empty level and almost-full threshold taken from input ports
(`ae_level`, `af_thresh`) instead of parameters.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `depth` | 4 | number of words |
| `err_mode` | 0 | 0, 1: error latched until reset; 2: that cycle only |
| `rst_mode` | 0 | 0: asynchronous reset; 1: synchronous |

## Ports

`AW` = `(depth > 1) ? $clog2(depth) : 1` (the RTL writes the expression out in full).

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `diag_n` | input | 1 | ignored (tie high) |
| `ae_level` | input | `AW` | almost_empty level |
| `af_thresh` | input | `AW` | almost_full threshold |
| `we_n` | output | 1 | RAM write enable, active low; low in a cycle whose push is accepted |
| `empty` | output | 1 | n == 0 |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= `af_thresh` |
| `full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `wr_addr` | output | `AW` | next write slot |
| `rd_addr` | output | `AW` | oldest word |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the word count.

- `almost_empty = n <= ae_level` and `almost_full = n >= af_thresh`. Both levels are input ports of `AW` bits, so they cannot exceed 2^`AW` - 1 (depth-1 for a power-of-two depth).
- Otherwise as `DW_fifoctl_s1_sf`: a push is accepted when not full, or when full with a pop in the same cycle; a pop when empty is ignored. `we_n` is combinational. empty n == 0, half_full n >= (depth+1)/2, full n == depth.
- `error` = push while full without a pop, or pop while empty. `err_mode` 0 and 1: latched until reset; 2: that cycle only.
- `rst_mode` 0 asynchronous, 1 synchronous. `diag_n` is ignored.

## Implementation

- Same structure as `DW_fifoctl_s1_sf`: write/read pointers, a clog2(depth+1)-bit word counter and an error flop; the almost flags compare the counter with the level ports.
- `rst_mode` selects the reset style with a `generate`. No internal helpers instantiated.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_fifoctl_s1_df_ref` in `tests/spec/mem_ref.v`, random simulation, `diag_n` tied high, random reset pulses. Coverage (fewest steps at 1): empty 1575, full 1250, almost_empty 8911, almost_full 9056, half_full 6565, error 1460, we_n 10293.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| depth=4, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 46 / 424.2 um^2 |
| depth=7, err_mode=2, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 59 / 473.0 um^2 |
| depth=16, err_mode=1, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 75 / 719.4 um^2 |

- Planted bugs (`tests/controls.d/mem.yaml`): "almost_full threshold off by one" in `DW_fifoctl_s1_df.v`, run on `DW_fifo_s1_df` — caught (spec FAIL).

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_fifoctl_s1_df_props.v` (port level, from the contract), harness `tests/formal/mem/DW_fifoctl_s1_df_fv.v`, settings `tests/formal/mem/DW_fifoctl_s1_df.formal.yaml`.
- What they check: as [DW_fifoctl_s1_sf](DW_fifoctl_s1_sf.md) (word count, `we_n`, flags, error per err_mode, RAM address order and no overwrite of a tracked word's slot), with `almost_empty = n <= ae_level` and `almost_full = n >= af_thresh` for every value of the level ports, which may change every cycle.
- Configurations: the three manifest ones, {4, 0, 0}, {7, 2, 1}, {16, 1, 0} (depth, err_mode, rst_mode).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_fifoctl_s1_df`): PROVEN (abc pdr, no helper invariants) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_fifo1.yaml`): 3: write address wrapping one slot late at depth 7, almost_empty level off by one, pop while empty not flagged — all caught. The `tests/controls.d/mem.yaml` bug in this file (almost_full off by one) runs on `DW_fifo_s1_df` and is caught there.

## Example

```verilog
DW_fifoctl_s1_df #(.depth(4), .err_mode(0), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
  .diag_n(1'b1), .ae_level(ae_level), .af_thresh(af_thresh), .we_n(we_n),
  .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
  .almost_full(almost_full), .full(full), .error(error),
  .wr_addr(wr_addr), .rd_addr(rd_addr));
```
