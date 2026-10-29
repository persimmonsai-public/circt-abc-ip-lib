# DW_ram_rw_s_dff — flip-flop RAM, one shared address, synchronous write, asynchronous read

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_ram_rw_s_dff.v` |
| ChipWare | [CW_ram_rw_s_dff](CW_ram_rw_s_dff.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_ram_rw_s_dff_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
A flip-flop RAM of `depth` words of `data_width` bits with a single address
`rw_addr` used for both reading and writing. A write happens on the rising
edge of `clk` when `cs_n` and `wr_n` are both low. The read is combinational:
`data_out = mem[rw_addr]`.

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
| `rw_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | read/write address |
| `data_in` | input | `data_width` | write data |
| `data_out` | output | `data_width` | read data, `mem[rw_addr]` |

## Behaviour
- Write: `mem[rw_addr] <= data_in` on `clk` when `cs_n = 0` and `wr_n = 0`.
- `data_out` does not depend on `cs_n` (library-defined).
- During a write cycle `data_out` shows the old word until the clock edge (library-defined).
- An address >= `depth` reads 0 and a write to it is dropped (library-defined).
- `rst_n` clears every word; `rst_mode` 0 asynchronous, 1 synchronous.

## Implementation
- Array of `depth` flop words, written under a `generate` that picks the async or sync reset form; combinational read mux with an out-of-range guard.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) compares the block cycle by cycle with `DW_ram_rw_s_dff_ref` in `tests/spec/mem_ref.v` (per-word loops), in phased random simulation (20,000 steps); data is compared every step.
- Netlist: synthesis on SKY130 HD and Nangate45, then a formal check against the RTL; `BOUNDED(8)/SIM_PASS` = 8-cycle bounded proof from reset plus gate-level simulation.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_width=8, depth=8, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 182 / 2691.3 um^2 |
| data_width=16, depth=6, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 280 / 3362.0 um^2 |

- Planted bugs: none in `tests/controls.d/mem.yaml` target `DW_ram_rw_s_dff.v`.

### Formal

- Properties: `tests/formal/mem/DW_ram_rw_s_dff_props.v` (port level, from the contract), harness `tests/formal/mem/DW_ram_rw_s_dff_fv.v`, settings `tests/formal/mem/DW_ram_rw_s_dff.formal.yaml`.
- What they check: one word at an arbitrary address A is mirrored by ghost state rebuilt from the ports: `mem[rw_addr] <= data_in` on `clk` only with `cs_n` and `wr_n` both low; `data_out = mem[rw_addr]` shows the old word during a write cycle; an address >= depth reads 0 and is never written; `rst_n` clears every word (rst_mode 0: reads give 0 while `rst_n` is low; 1: cleared on the clock edge).
- Configurations: {8, 8, 0}, {16, 6, 1}, {2, 16, 1} (data_width, depth, rst_mode).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_ram_rw_s_dff`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_ram.yaml`): 3: write-through read; chip select ignored; rst_mode 1 resets asynchronously — all caught.

## Example
```verilog
DW_ram_rw_s_dff #(.data_width(8), .depth(8), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n),
  .rw_addr(rw_addr), .data_in(data_in), .data_out(data_out));
```
