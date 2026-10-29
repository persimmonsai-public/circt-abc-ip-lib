# DW_fifo_s1_sf — single-clock FIFO with static flags and flip-flop memory

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_fifo_s1_sf.v` |
| ChipWare | [CW_fifo_s1_sf](CW_fifo_s1_sf.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_fifo_s1_sf_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A synchronous (single-clock) FIFO of `depth` words of `width` bits, with a flip-flop memory, active-low push and pop requests, static status flags derived from the word count, and an error flag. `data_out` shows the oldest word.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | word width |
| `depth` | 4 | number of words |
| `ae_level` | 1 | almost_empty when count <= `ae_level` |
| `af_level` | 1 | almost_full when count >= `depth - af_level` |
| `err_mode` | 0 | 0, 1: error latched until reset; 2: error for that cycle only |
| `rst_mode` | 0 | 0 async reset incl. memory; 1 sync incl. memory; 2 async, memory not reset; 3 sync, memory not reset |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock (rising edge) |
| `rst_n` | input | 1 | reset, active low (async or sync per `rst_mode`) |
| `push_req_n` | input | 1 | push request, active low |
| `pop_req_n` | input | 1 | pop request, active low |
| `diag_n` | input | 1 | diagnostic control; accepted and ignored (tie high) |
| `data_in` | input | `width` | push data |
| `empty` | output | 1 | count == 0 |
| `almost_empty` | output | 1 | count <= `ae_level` |
| `half_full` | output | 1 | count >= (`depth`+1)/2 |
| `almost_full` | output | 1 | count >= `depth - af_level` |
| `full` | output | 1 | count == `depth` |
| `error` | output | 1 | push while full without a pop, or pop while empty |
| `data_out` | output | `width` | oldest word |

## Behaviour

- Library-defined, push when full: accepted only if a pop happens in the same cycle. A pop when empty is ignored.
- Library-defined `error`: push while full without a pop, or pop while empty. `err_mode` 0 and 1 latch it until reset; 2 shows it for that cycle only.
- Library-defined: `err_mode = 0` behaves like `err_mode = 1`; the pointer-consistency check is not implemented, because binary pointers plus a count register have no inconsistent state.
- Library-defined: `diag_n` is ignored (tie high).
- Library-defined: `data_out` when empty is not meaningful and is a don't-care in the checks. The family page calls it "the last word read (stale)", but the RTL drives `mem[rd_ptr]`, which after a pop is the slot *after* the last word read: whatever that slot holds (its reset value, or an older word written there earlier), not necessarily the last word read.
- `rst_mode` 2 and 3 leave the memory contents unreset. `rst_mode = 3` is not in the manifest.

## Implementation

- Flip-flop memory addressed by binary write/read pointers that wrap at `depth`, plus a word-count register from which all flags are decoded.
- `data_out = mem[rd_ptr]` (combinational read).

## Verification

- Spec: `tests/spec/seq_ref.v` module `DW_fifo_s1_sf_ref`: an independent reference model compared cycle by cycle with the block by random simulation (manifest `kind: seq`, clock `clk`, reset `rst_n`; `diag_n` tied high, `data_out` a don't-care while `empty`). The reference is a shift-register queue rather than a circular buffer.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, depth=4, ae_level=1, af_level=1, err_mode=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 117 / 1779.2 um^2 |
| width=16, depth=7, ae_level=2, af_level=2, err_mode=2, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 383 / 4394.2 um^2 |
| width=32, depth=16, ae_level=4, af_level=4, err_mode=1, rst_mode=2 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 1421 / 19174.6 um^2 |

Planted bugs (`flow/controls.py`):

- Spec: `DW_fifo_s1_sf.v`, config width=8, depth=4, ae_level=1, af_level=1, err_mode=0, rst_mode=0: `(cnt >= depth - af_level)` changed to `(cnt > depth - af_level)` ("almost_full off by one").
- Netlist: one gate swapped in the sky130hd netlist of config `width8_depth4_ae_level1_af_level1_err_mode0_rst_mode0` (NETLIST_BUGS).

### Formal (phase-0 pilot)

- Properties: `tests/formal/orig/DW_fifo_s1_sf_props.v` (port level, from the contract), harness `tests/formal/orig/DW_fifo_s1_sf_fv.v`.
- What they check: word count; empty/full/almost_empty/almost_full/half_full against their thresholds; error (push while full without pop, pop while empty), latched or per-cycle by err_mode; data integrity and FIFO order (one arbitrary pushed word is tracked to the head).
- Configurations: {8, 4, 1, 1, 0, 0}, {16, 7, 2, 2, 2, 1}, {2, 16, 4, 4, 1, 2} (width, depth, ae_level, af_level, err_mode, rst_mode); data width does not matter to the tracked-word proof.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_fifo_s1_sf`): PROVEN (abc pdr) and COVERED at all three.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: almost_full off by one, read pointer wrapping one slot late at depth 7, error not latched — all caught.

## Example

```verilog
DW_fifo_s1_sf #(.width(8), .depth(4), .ae_level(1), .af_level(1),
                .err_mode(0), .rst_mode(0)) u0 (
  .clk(clk), .rst_n(rst_n), .push_req_n(push_n), .pop_req_n(pop_n),
  .diag_n(1'b1), .data_in(din), .empty(empty), .almost_empty(aempty),
  .half_full(hfull), .almost_full(afull), .full(full), .error(err),
  .data_out(dout));
```
