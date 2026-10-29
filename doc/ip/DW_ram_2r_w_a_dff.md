# DW_ram_2r_w_a_dff — flip-flop RAM, strobed (asynchronous) write, two asynchronous read ports

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_ram_2r_w_a_dff.v` |
| ChipWare | [CW_ram_2r_w_a_dff](CW_ram_2r_w_a_dff.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_ram_2r_w_a_dff_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
A flip-flop RAM of `depth` words of `data_width` bits with one asynchronous
(strobed) write port and two combinational read ports. The write is clocked
by the rising edge of `wr_n` (or `test_clk` in test mode);
`data_rd1_out = mem[rd1_addr]`, `data_rd2_out = mem[rd2_addr]`.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `data_width` | 8 | word width |
| `depth` | 8 | number of words |
| `rst_mode` | 0 | 0: `rst_n` asynchronous, 1: synchronous to the write clock |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `rst_n` | input | 1 | reset, active low; clears every word |
| `cs_n` | input | 1 | chip select, active low |
| `wr_n` | input | 1 | write strobe, active low; its rising edge is the write clock in normal mode |
| `test_mode` | input | 1 | 1: `test_clk` is the write clock (scan) |
| `test_clk` | input | 1 | write clock in test mode |
| `rd1_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | read port 1 address |
| `rd2_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | read port 2 address |
| `wr_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | write address |
| `data_in` | input | `data_width` | write data |
| `data_rd1_out` | output | `data_width` | `mem[rd1_addr]` |
| `data_rd2_out` | output | `data_width` | `mem[rd2_addr]` |

## Behaviour
- Write clock is the **rising edge of `wr_n`** (the end of the write strobe); it writes `data_in` to the addressed word when `cs_n` is low. `cs_n`, the address and `data_in` must be stable around that edge (library-defined).
- `test_mode = 1`: the write clock is `test_clk`; a write happens on its rising edge while `cs_n` and `wr_n` are both low (library-defined).
- `rst_mode = 1`: reset is synchronous to the write clock, so it takes effect only on a write-clock edge; `rst_mode = 0` is asynchronous (library-defined).
- Read outputs do not depend on `cs_n`. An address >= `depth` reads 0 and is never written (library-defined).

## Implementation
- Flop array clocked by `wclk = test_mode ? test_clk : wr_n`, write enable `!cs_n && (!test_mode || !wr_n) && addr < depth`; async/sync reset chosen by `generate`; combinational read with an out-of-range guard.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_ram_2r_w_a_dff_ref` in `tests/spec/mem_ref.v` (per-word loops). Phased stimulus: `wr_n` is an `x_late` input that moves 0.5 ns after data/address/`cs_n`. Each config runs in two `x_variants`: normal mode (`test_mode` tied low) and test mode (`test_mode` tied high), 20,000 steps each.
- Netlist: the generic gate-level simulation runs only in test mode (`tie_high: [test_mode]`, `clock: test_clk`), because in normal mode `wr_n` is itself the clock and the generic testbench would race; the normal-mode write path is covered by the 8-cycle bounded proof.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_width=8, depth=8, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 234 / 3085.5 um^2 |
| data_width=12, depth=6, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 254 / 2892.8 um^2 |

- Planted bugs: none in `tests/controls.d/mem.yaml` target `DW_ram_2r_w_a_dff.v` (the strobed-write control targets `DW_ram_r_w_a_dff.v`).

### Formal

- Properties: `tests/formal/mem/DW_ram_2r_w_a_dff_props.v` (port level, from the contract), harness `tests/formal/mem/DW_ram_2r_w_a_dff_fv.v`, settings `tests/formal/mem/DW_ram_2r_w_a_dff.formal.yaml`.
- What they check: Multiclock (`multiclock on`, global clock; every input may change on every step). One word at an arbitrary address A is mirrored by ghost state rebuilt from the ports: the write clock is the rising edge of `wr_n` (test_mode 0) or of `test_clk` (test_mode 1); in normal mode that edge writes `data_in` to `mem[wr_addr]` while `cs_n` is low, in test mode while `cs_n` and `wr_n` are both low; no write happens without such an edge, and no other word changes; both read ports return `mem[rdN_addr]` independent of `cs_n`; an address >= depth reads 0 and is never written; `rst_n` clears every word (rst_mode 0: reads give 0 while `rst_n` is low; 1: only on a write-clock edge). Assumptions from the contract: `cs_n`, the address and `data_in` (and `wr_n` in test mode) are stable across the write-clock edge; `rst_n` does not change on a write-clock edge; `test_mode` is constant through a run (both values are explored in every configuration).
- Configurations: {8, 8, 0}, {12, 6, 1}, {2, 5, 0}, {2, 16, 1} (data_width, depth, rst_mode), each with test_mode 0 and 1.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_ram_2r_w_a_dff`): PROVEN (abc pdr, multiclock) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_ram.yaml`): 3: read port 2 decodes the write address; rst_mode 0 resets synchronously; synchronous reset leaves the last word uncleared — all caught.
- Limit: in the formal model a register samples the step before its clock edge, so the write enable is seen while `wr_n` is still low; whether `wr_n` is already high at the instant of the edge (an event-order race in simulation) cannot be told apart. The spec simulation covers that.

## Example
```verilog
DW_ram_2r_w_a_dff #(.data_width(8), .depth(8), .rst_mode(0)) u0 (
  .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .test_mode(1'b0), .test_clk(1'b0),
  .rd1_addr(rd1_addr), .rd2_addr(rd2_addr), .wr_addr(wr_addr),
  .data_in(data_in), .data_rd1_out(q1), .data_rd2_out(q2));
```
