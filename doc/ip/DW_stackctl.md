# DW_stackctl — single-clock stack (LIFO) controller

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_stackctl.v` |
| ChipWare | [CW_stackctl](CW_stackctl.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_stackctl_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
Controller for a stack of `depth` words held in an external RAM with a
synchronous write port and an asynchronous read port (for example
[DW_ram_r_w_s_dff](DW_ram_r_w_s_dff.md); [DW_stack](DW_stack.md) is that
combination). It keeps the word count n, produces the RAM write enable and
addresses, and the `empty`, `full` and `error` flags.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `depth` | 8 | number of words |
| `err_mode` | 0 | 0: `error` latched until reset; 1: that cycle only |
| `rst_mode` | 0 | 0: `rst_n` asynchronous, 1: synchronous |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `we_n` | output | 1 | RAM write enable, low in a cycle whose push is accepted |
| `empty` | output | 1 | n == 0 |
| `full` | output | 1 | n == `depth` |
| `error` | output | 1 | push while full, or pop (without a push) while empty |
| `wr_addr` | output | `(depth > 1) ? $clog2(depth) : 1` | RAM write address |
| `rd_addr` | output | `(depth > 1) ? $clog2(depth) : 1` | RAM read address (top of stack) |

## Behaviour
- A push is accepted unless the stack is full. A push request wins over a pop requested in the same cycle; the pop is then ignored and is not an error (library-defined).
- `error` = push while full, or pop (without a push) while empty. `err_mode 0` latches it until reset; `1` shows it for that cycle only (library-defined). `error` is registered.
- `we_n` is combinational: low in a cycle whose push is accepted.
- `wr_addr` = n (the free slot above the top), held at `depth-1` when full (library-defined).
- `rd_addr` = n-1 (the top), or 0 when empty (library-defined).

## Implementation
- A `$clog2(depth+1)`-bit count register and an error register, with async or sync reset chosen by `generate`; flags and addresses are decoded combinationally from the count.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_stackctl_ref` in `tests/spec/mem_ref.v` (an array indexed by the count), 20,000-step phased random simulation, random resets (`x_reset_p: 0.0005`), `x_cover: [empty, full, error, we_n]`. Fewest steps seen at 1 over the configs: empty 322, full 8724, error 5260, we_n 14356.
- Netlist: synthesis on SKY130 HD and Nangate45 plus formal check (`PASS`) or 8-cycle bounded proof plus gate-level simulation (`BOUNDED(8)/SIM_PASS`).

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| depth=8, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 32 / 277.8 um^2 |
| depth=5, err_mode=1, rst_mode=1 | SIM_PASS | PASS / PASS | 31 / 240.2 um^2 |

- Planted bugs: `tests/controls.d/mem.yaml` changes `wire pop  = ~pop_req_n & push_req_n & ~is_empty;` to drop `push_req_n` in `DW_stackctl.v` (simultaneous push and pop both performed), run through `DW_stack` (width=8, depth=8, err_mode=0, rst_mode=0); the spec check reports FAIL (caught, `results/controls.md`).

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_stackctl_props.v` (port level, from the contract), harness `tests/formal/mem/DW_stackctl_fv.v`, settings `tests/formal/mem/DW_stackctl.formal.yaml`.
- What they check: word count; empty/full; push wins over a pop requested in the same cycle (even a refused push); error (push while full, pop without push while empty), latched (err_mode 0) or per-cycle (1); `we_n` low exactly when a push is accepted; `wr_addr` = n, held at depth-1 when full; `rd_addr` = n-1, 0 when empty.
- Configurations: the two manifest configurations (depth 8, 5; err_mode 0, 1; rst_mode 0, 1) plus depth 3 and depth 1.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_stackctl`, 24 s for all four): PROVEN (abc pdr) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3 added in `tests/controls.d/formal_fifo2.yaml` (the existing mem.yaml bug in this file runs on `DW_stack`): `wr_addr` not held at depth-1 when full, a pop while empty flagged as an error although a push wins, push no longer winning (on the controller) — all caught.

## Example
```verilog
DW_stackctl #(.depth(8), .err_mode(0), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
  .we_n(we_n), .empty(empty), .full(full), .error(error),
  .wr_addr(wr_addr), .rd_addr(rd_addr));
```
