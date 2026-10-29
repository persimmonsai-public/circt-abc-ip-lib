# DW_ram_2r_w_s_dff — flip-flop RAM, synchronous write port, two asynchronous read ports

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_ram_2r_w_s_dff.v` |
| ChipWare | [CW_ram_2r_w_s_dff](CW_ram_2r_w_s_dff.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_ram_2r_w_s_dff_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
A flip-flop register file of `depth` words of `data_width` bits with one
synchronous write port and two independent combinational read ports.
`mem[wr_addr] <= data_in` on `clk` when `cs_n` and `wr_n` are both low;
`data_rd1_out = mem[rd1_addr]` and `data_rd2_out = mem[rd2_addr]`.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `data_width` | 8 | word width |
| `depth` | 8 | number of words |
| `rst_mode` | 0 | 0: `rst_n` asynchronous, 1: synchronous |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | write clock |
| `rst_n` | input | 1 | reset, active low; clears every word |
| `cs_n` | input | 1 | chip select, active low |
| `wr_n` | input | 1 | write enable, active low |
| `rd1_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | read port 1 address |
| `rd2_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | read port 2 address |
| `wr_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | write address |
| `data_in` | input | `data_width` | write data |
| `data_rd1_out` | output | `data_width` | `mem[rd1_addr]` |
| `data_rd2_out` | output | `data_width` | `mem[rd2_addr]` |

## Behaviour
- Read outputs do not depend on `cs_n` (library-defined).
- An address >= `depth` reads 0, and a write to it is dropped (library-defined).
- Read is combinational, so a word written on an edge is visible on the read ports after that edge.
- `rst_n` clears every word; `rst_mode` 0 asynchronous, 1 synchronous.

## Implementation
- Array of `depth` flop words with async/sync reset chosen by `generate`; two combinational read muxes with an out-of-range guard.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_ram_2r_w_s_dff_ref` in `tests/spec/mem_ref.v` (per-word loops), phased random simulation of 20,000 steps; data compared every step.
- Netlist: synthesis on SKY130 HD and Nangate45 plus formal check; `BOUNDED(8)/SIM_PASS` = 8-cycle bounded proof plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_width=8, depth=8, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 235 / 3075.4 um^2 |
| data_width=12, depth=5, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 245 / 2575.0 um^2 |

- Planted bugs: none in `tests/controls.d/mem.yaml` target `DW_ram_2r_w_s_dff.v`.

### Formal

- Properties: `tests/formal/mem/DW_ram_2r_w_s_dff_props.v` (port level, from the contract), harness `tests/formal/mem/DW_ram_2r_w_s_dff_fv.v`, settings `tests/formal/mem/DW_ram_2r_w_s_dff.formal.yaml`.
- What they check: one word at an arbitrary address A is mirrored by ghost state rebuilt from the ports: a write happens on `clk` only with `cs_n` and `wr_n` both low and changes only `mem[wr_addr]`; both read ports return `mem[rdN_addr]` independent of `cs_n`; an address >= depth reads 0 on either port and a write to it is dropped; `rst_n` clears every word (rst_mode 0: reads give 0 while `rst_n` is low; 1: cleared on the clock edge).
- Configurations: {8, 8, 0}, {12, 5, 1}, {2, 16, 1} (data_width, depth, rst_mode).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_ram_2r_w_s_dff`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_ram.yaml`): 3: read port 2 decodes port 1's address; last word never written; read port 1 range check off by one — all caught.

## Example
```verilog
DW_ram_2r_w_s_dff #(.data_width(8), .depth(8), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n),
  .rd1_addr(rd1_addr), .rd2_addr(rd2_addr), .wr_addr(wr_addr),
  .data_in(data_in), .data_rd1_out(q1), .data_rd2_out(q2));
```
