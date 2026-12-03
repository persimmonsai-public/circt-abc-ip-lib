# DW_ram_2r_2w_s_dff — flip-flop register file, two synchronous write ports, two asynchronous read ports

[Index](README.md) · [Family: Memories, FIFOs, stacks and clock-domain crossing](../families/mem.md)

| | |
|---|---|
| Family | mem |
| RTL | `rtl/dw/DW_ram_2r_2w_s_dff.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_ram_2r_2w_s_dff_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function
A flip-flop register file of 2^`addr_width` words of `width` bits with two
synchronous write ports and two combinational read ports. Write port N
stores `data_wN` at `addr_wN` on `clk` when `en_wN_n` is low. Read port N
outputs `mem[addr_rN]` while `en_rN_n` is low. The block is not in the
chisel-chipware tables, so it has no ChipWare wrapper.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | word width |
| `addr_width` | 3 | address width; the RAM holds 2^`addr_width` words |
| `rst_mode` | 0 | 0: `rst_n` asynchronous, 1: synchronous |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low; clears every word |
| `en_w1_n` | input | 1 | write port 1 enable, active low |
| `addr_w1` | input | `addr_width` | write port 1 address |
| `data_w1` | input | `width` | write port 1 data |
| `en_w2_n` | input | 1 | write port 2 enable, active low |
| `addr_w2` | input | `addr_width` | write port 2 address |
| `data_w2` | input | `width` | write port 2 data |
| `en_r1_n` | input | 1 | read port 1 enable, active low |
| `addr_r1` | input | `addr_width` | read port 1 address |
| `data_r1` | output | `width` | read port 1 data |
| `en_r2_n` | input | 1 | read port 2 enable, active low |
| `addr_r2` | input | `addr_width` | read port 2 address |
| `data_r2` | output | `width` | read port 2 data |

## Behaviour
- When both write ports address the same word in one cycle, port 1's data is written (library-defined).
- A read port with `en_rN_n = 1` outputs 0 (library-defined).
- Read is combinational: `data_rN = mem[addr_rN]` while `en_rN_n = 0`.
- Every address is in range (the array has exactly 2^`addr_width` words).
- `rst_n` clears every word; `rst_mode` 0 asynchronous, 1 synchronous (library-defined).

## Implementation
- One flop word per address in a `generate` loop; each word's write enable is the OR of the two ports' address matches, and its data mux tests port 1 first.
- Two combinational read muxes gated by `en_rN_n`.

## Verification
- Spec: `flow/hooks/mem.py` (`spec_hook: "mem:spec"`) against `DW_ram_2r_2w_s_dff_ref` in `tests/spec/mem_ref.v` (per-word loops). Manifest bias: `en_w1_n`/`en_w2_n` 0.5, `en_r1_n`/`en_r2_n` 0.3.
- Elaboration-checked in Icarus, Verilator and circt-verilog; not yet run through `flow/regress.py`.

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, addr_width=3, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 337 / 3748.6 um² |
| width=5, addr_width=1, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 63 / 553.0 um² |
| width=16, addr_width=4, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 1469 / 13800.7 um² |

- Planted bugs (`tests/controls.d/mem.yaml`, not yet run through `flow/controls.py`): in `DW_ram_2r_2w_s_dff.v`, the collision mux is changed so port 2 wins a same-address write (config width=8, addr_width=3, rst_mode=0).

### Formal

- Properties: `tests/formal/mem/DW_ram_2r_2w_s_dff_props.v` (port level, from the contract), harness `tests/formal/mem/DW_ram_2r_2w_s_dff_fv.v`, settings `tests/formal/mem/DW_ram_2r_2w_s_dff.formal.yaml`.
- What they check: one word at an arbitrary address A is mirrored by ghost state rebuilt from the ports: each write port with `en_wN_n` low writes `mem[addr_wN]`; on a same-address collision port 1's data is kept; `data_rN = mem[addr_rN]` while `en_rN_n` is low, else 0; `rst_n` clears every word (rst_mode 0: reads give 0 while `rst_n` is low; 1: cleared on the clock edge).
- Configurations: {8, 3, 0}, {5, 1, 1}, {2, 4, 0}, {3, 2, 1} (width, addr_width, rst_mode); the 16-bit, 16-word manifest config is replaced by a 2-bit one.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_ram_2r_2w_s_dff`): PROVEN (abc pdr) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_ram.yaml`, `tests/controls.d/mem.yaml`): 4: port 2 wins a same-address write; disabled read port 2 does not read 0; write port 2 ignores its enable; rst_mode 1 resets asynchronously — all caught.

## Example
```verilog
DW_ram_2r_2w_s_dff #(.width(8), .addr_width(3), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n),
  .en_w1_n(en_w1_n), .addr_w1(addr_w1), .data_w1(data_w1),
  .en_w2_n(en_w2_n), .addr_w2(addr_w2), .data_w2(data_w2),
  .en_r1_n(en_r1_n), .addr_r1(addr_r1), .data_r1(data_r1),
  .en_r2_n(en_r2_n), .addr_r2(addr_r2), .data_r2(data_r2));
```
