# DW_fifoctl_s1_sf — single-clock FIFO controller with static flags

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_fifoctl_s1_sf.v` |
| ChipWare | [CW_fifoctl_s1_sf](CW_fifoctl_s1_sf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fifoctl_s1_sf_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Synchronous (single-clock) FIFO controller with static flags for an external
RAM with a synchronous write port and an asynchronous read port (e.g.
`DW_ram_r_w_s_dff`). It keeps write and read pointers and a word count,
drives the RAM write enable and addresses, and produces the empty /
almost-empty / half-full / almost-full / full flags and an error flag. Push,
pop, flag and error rules are exactly those of `DW_fifo_s1_sf`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `depth` | 4 | number of words |
| `ae_level` | 1 | almost_empty when n <= `ae_level` |
| `af_level` | 1 | almost_full when n >= depth - `af_level` |
| `err_mode` | 0 | 0, 1: error latched until reset; 2: that cycle only |
| `rst_mode` | 0 | 0: asynchronous reset; 1: synchronous |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low (`rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `diag_n` | input | 1 | ignored (tie high) |
| `we_n` | output | 1 | RAM write enable, active low; low in a cycle whose push is accepted |
| `empty` | output | 1 | n == 0 |
| `almost_empty` | output | 1 | n <= `ae_level` |
| `half_full` | output | 1 | n >= (depth+1)/2 |
| `almost_full` | output | 1 | n >= depth - `af_level` |
| `full` | output | 1 | n == depth |
| `error` | output | 1 | error flag |
| `wr_addr` | output | `(depth > 1) ? $clog2(depth) : 1` | next write slot |
| `rd_addr` | output | `(depth > 1) ? $clog2(depth) : 1` | oldest word |

## Behaviour

All of the following is library-defined (no datasheet was used; `tests/spec/mem_ref.v` pins it down). n is the word count.

- A push is accepted when the FIFO is not full, or when it is full and a pop happens in the same cycle. A pop when empty is ignored.
- `we_n` is combinational: low in the cycle a push is accepted. `wr_addr` is the next write slot, `rd_addr` the oldest word.
- Flags: empty n == 0; almost_empty n <= `ae_level`; half_full n >= (depth+1)/2; almost_full n >= depth - `af_level`; full n == depth.
- `error` = push while full without a pop, or pop while empty. `err_mode` 0 and 1: latched until reset (`err_mode 0` behaves like `1`); 2: that cycle only.
- `rst_mode` 0 asynchronous, 1 synchronous. `diag_n` is ignored.

## Implementation

- Write and read pointers (wrap at depth-1), a clog2(depth+1)-bit word counter and an error flop; flags compared combinationally from the counter.
- `rst_mode` selects an asynchronous or synchronous reset with a `generate`. No internal helpers instantiated.

## Verification

- Spec check: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_fifoctl_s1_sf_ref` in `tests/spec/mem_ref.v` (queue / head index plus count), random simulation, `diag_n` tied high, random reset pulses (`x_reset_p` 0.0005). Coverage (fewest steps at 1): empty 1155, full 1017, almost_empty 5600, almost_full 3819, half_full 6023, error 1310, we_n 10195.
- Manifest configurations; numbers are from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| depth=4, ae_level=1, af_level=1, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 35 / 367.9 um^2 |
| depth=7, ae_level=2, af_level=2, err_mode=2, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 49 / 421.7 um^2 |
| depth=16, ae_level=3, af_level=5, err_mode=1, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 62 / 644.4 um^2 |

- Planted bugs (`tests/controls.d/mem.yaml`): none target this block or `DW_fifoctl_s1_sf.v`.

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_fifoctl_s1_sf_props.v` (port level, from the contract), harness `tests/formal/mem/DW_fifoctl_s1_sf_fv.v`, settings `tests/formal/mem/DW_fifoctl_s1_sf.formal.yaml`.
- What they check: word count; `we_n` low exactly when a push is accepted (including a push into a full FIFO with a pop); empty/full/almost_empty/almost_full/half_full against their thresholds; error (push while full without pop, pop while empty), latched or per-cycle by err_mode; the RAM addresses: an accepted push writes a slot < depth, and one arbitrary pushed word's slot is never written again while the word is stored and is `rd_addr` exactly when the word reaches the head (FIFO order, no overwrite, for any external RAM).
- Configurations: the three manifest ones, {4, 1, 1, 0, 0}, {7, 2, 2, 2, 1}, {16, 3, 5, 1, 0} (depth, ae_level, af_level, err_mode, rst_mode).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_fifoctl_s1_sf`): PROVEN (abc pdr, no helper invariants) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_fifo1.yaml`): 3: read address wrapping one slot late at depth 7, error not latched in err_mode 0, push into a full FIFO with a pop rejected — all caught.

## Example

```verilog
DW_fifoctl_s1_sf #(.depth(4), .ae_level(1), .af_level(1), .err_mode(0),
                   .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
  .diag_n(1'b1), .we_n(we_n), .empty(empty), .almost_empty(almost_empty),
  .half_full(half_full), .almost_full(almost_full), .full(full), .error(error),
  .wr_addr(wr_addr), .rd_addr(rd_addr));
```
