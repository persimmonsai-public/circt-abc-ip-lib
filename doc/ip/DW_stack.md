# DW_stack — single-clock stack (LIFO) with a flip-flop memory

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_stack.v`, `rtl/dw/DW_stackctl.v`, `rtl/dw/DW_ram_r_w_s_dff.v` |
| ChipWare | [CW_stack](CW_stack.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_stack_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
A stack of `depth` words of `width` bits: [DW_stackctl](DW_stackctl.md)
driving a [DW_ram_r_w_s_dff](DW_ram_r_w_s_dff.md). `data_in` is pushed with
`push_req_n`, the top word is removed with `pop_req_n`, and `data_out` shows
the top of stack.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | word width |
| `depth` | 8 | number of words |
| `err_mode` | 0 | 0: `error` latched until reset; 1: that cycle only |
| `rst_mode` | 0 | 0 async reset incl. memory; 1 sync incl. memory; 2 async, memory not reset; 3 sync, memory not reset |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `data_in` | input | `width` | word to push |
| `empty` | output | 1 | stack empty |
| `full` | output | 1 | stack full |
| `error` | output | 1 | push while full, or pop (without a push) while empty |
| `data_out` | output | `width` | top of stack |

## Behaviour
- Push/pop rules, flags and error as `DW_stackctl`: a push request wins over a pop requested in the same cycle; the pop is then ignored and is not an error (library-defined).
- `err_mode 0` latches `error` until reset; `1` shows it for that cycle only (library-defined).
- `data_out` is the top word and is a don't-care when empty (library-defined).
- `rst_mode` 0..3 works as in the FIFOs: bit 0 selects sync reset, values 2 and 3 leave the memory un-reset (library-defined).

## Implementation
- `DW_stackctl` (`rst_mode % 2`) produces `we_n`, `wr_addr`, `rd_addr`; `DW_ram_r_w_s_dff` (`cs_n` tied low, `rst_n` tied high when `rst_mode >= 2`) holds the words and reads the top asynchronously.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_stack_ref` in `tests/spec/mem_ref.v` (an array indexed by the count), 20,000-step phased random simulation, random resets, `data_out` don't-care while `empty`, `x_cover: [empty, full, error]`. Fewest steps seen at 1: empty 259, full 8914, error 5150.
- Netlist: synthesis on SKY130 HD and Nangate45; 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, depth=8, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 217 / 3027.9 um^2 |
| width=16, depth=5, err_mode=1, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 287 / 3065.4 um^2 |
| width=8, depth=4, err_mode=0, rst_mode=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 119 / 1574.0 um^2 |

- Planted bugs: `tests/controls.d/mem.yaml` makes a simultaneous push and pop both happen (push no longer wins) in `DW_stackctl.v`, config width=8, depth=8, err_mode=0, rst_mode=0; the spec check reports FAIL (caught, `results/controls.md`).

### Formal (phase 1)

- Properties: `tests/formal/mem/DW_stack_props.v` (port level, from the contract), harness `tests/formal/mem/DW_stack_fv.v`, settings `tests/formal/mem/DW_stack.formal.yaml`.
- What they check: word count; empty/full; push wins over a pop requested in the same cycle (even a refused push); error (push while full, pop without push while empty), latched (err_mode 0) or per-cycle (1); data integrity and LIFO order (one arbitrary pushed word is tracked with the count of words pushed above it, and `data_out` must show it whenever it is on top).
- Configurations: the three manifest configurations (err_mode 0, 1; rst_mode 0, 1, 2; depths 8, 5, 4) plus {width 4, depth 3, err_mode 1, rst_mode 3}.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_stack`, 21 s for all four): PROVEN (abc pdr) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: the existing "push no longer wins" (mem.yaml), and 2 added in `tests/controls.d/formal_fifo2.yaml`: `rd_addr` pointing at the free slot above the top, err_mode sense inverted — all caught.

## Example
```verilog
DW_stack #(.width(8), .depth(8), .err_mode(0), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
  .data_in(data_in), .empty(empty), .full(full), .error(error), .data_out(data_out));
```
