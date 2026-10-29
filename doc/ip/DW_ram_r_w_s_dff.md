# DW_ram_r_w_s_dff — flip-flop RAM, synchronous write, asynchronous read

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_ram_r_w_s_dff.v` |
| ChipWare | [CW_ram_r_w_s_dff](CW_ram_r_w_s_dff.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_ram_r_w_s_dff_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `depth` x `data_width` register file built from flip-flops, with one synchronous write port and one asynchronous (combinational) read port. A write happens on the clock edge when `cs_n` and `wr_n` are both low. `rst_n` clears every word.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `data_width` | 8 | word width |
| `depth` | 8 | number of words |
| `rst_mode` | 0 | 0 = asynchronous reset, 1 = synchronous reset |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock (rising edge) |
| `rst_n` | input | 1 | reset, active low: clears every word |
| `cs_n` | input | 1 | chip select, active low |
| `wr_n` | input | 1 | write enable, active low |
| `rd_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | read address |
| `wr_addr` | input | `(depth > 1) ? $clog2(depth) : 1` | write address |
| `data_in` | input | `data_width` | write data |
| `data_out` | output | `data_width` | `mem[rd_addr]` |

## Behaviour

- Library-defined `rst_mode`: 0 = asynchronous reset, 1 = synchronous.
- Library-defined: an out-of-range `rd_addr` (>= `depth`) reads 0; out-of-range writes are dropped.
- The read is not gated by `cs_n`.

## Implementation

- `depth` flip-flop words with per-word write enable; the read is a combinational multiplexer.
- Also instantiated as the storage of `DW_fifo_s1_df`, `DW_fifo_s2_sf`, `DW_asymfifo_s1_sf`, `DW_asymfifo_s1_df` and `DW_stack`.

## Verification

- Spec: `tests/spec/seq_ref.v` module `DW_ram_r_w_s_dff_ref`: an independent reference model compared cycle by cycle with the block by random simulation (manifest `kind: seq`, clock `clk`, reset `rst_n`).
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| data_width=8, depth=8, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 188 / 2728.9 um^2 |
| data_width=16, depth=6, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 268 / 3315.7 um^2 |
| data_width=32, depth=16, rst_mode=0 | SIM_PASS | TIMEOUT/SIM_PASS / TIMEOUT/SIM_PASS | 1352 / 21290.4 um^2 |

Planted bugs (`flow/controls.py`):

- `DW_ram_r_w_s_dff.v`, config data_width=8, depth=8, rst_mode=0: `wire we = !cs_n && !wr_n` changed to `wire we = !wr_n` ("chip select ignored").

### Formal

- Properties: `tests/formal/mem/DW_ram_r_w_s_dff_props.v` (port level, from the contract), harness `tests/formal/mem/DW_ram_r_w_s_dff_fv.v`, settings `tests/formal/mem/DW_ram_r_w_s_dff.formal.yaml`.
- What they check: one word at an arbitrary address A is mirrored by ghost state rebuilt from the ports: a write happens on `clk` only with `cs_n` and `wr_n` both low and changes only `mem[wr_addr]`; `data_out = mem[rd_addr]` independent of `cs_n`; an address >= depth reads 0 and a write to it is dropped; `rst_n` clears every word (rst_mode 0: reads give 0 while `rst_n` is low; 1: cleared on the clock edge).
- Configurations: {8, 8, 0}, {16, 6, 1}, {2, 16, 0}, {3, 5, 0} (data_width, depth, rst_mode); the 32-bit manifest config is replaced by a 2-bit one at the same depth (data width does not matter to the tracked-address proof).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_ram_r_w_s_dff`): PROVEN (abc pdr) and COVERED at all four.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_ram.yaml`, `flow/controls.py`): 4: chip select ignored; out-of-range read not 0 at depth 6; write strobe ignored; rst_mode 0 resets synchronously — all caught.

## Example

```verilog
DW_ram_r_w_s_dff #(.data_width(8), .depth(8), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n),
  .rd_addr(rd_addr), .wr_addr(wr_addr), .data_in(din), .data_out(dout));
```
