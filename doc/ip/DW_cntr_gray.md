# DW_cntr_gray — Gray-code counter with init and load

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW_cntr_gray.v`, `rtl/dw/DW_inc_gray.v` |
| ChipWare | [CW_cntr_gray](CW_cntr_gray.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_cntr_gray_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `width`-bit counter whose state and output are Gray coded. It has an asynchronous reset, a synchronous clear (`init_n`), a synchronous load of a Gray-coded `data` word and a count enable that advances one Gray step per clock.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock (rising edge) |
| `rst_n` | input | 1 | asynchronous reset, active low: count = 0 |
| `init_n` | input | 1 | synchronous clear, active low: count = 0 |
| `load_n` | input | 1 | synchronous load, active low: count = `data` |
| `data` | input | `width` | load value, Gray coded |
| `cen` | input | 1 | count enable, active high |
| `count` | output | `width` | counter value, Gray coded |

## Behaviour

- Library-defined: `data` is Gray coded (loaded as is, not converted).
- Library-defined priority: `init_n`, then `load_n`, then `cen`.
- Counting wraps from the last Gray code back to 0.

## Implementation

- A `width`-bit Gray register; the next value comes from an instance of `DW_inc_gray` with `ci = 1`.

## Verification

- Spec: `tests/spec/seq_ref.v` module `DW_cntr_gray_ref`: an independent reference model compared cycle by cycle with the block by random simulation (manifest `kind: seq`, clock `clk`, reset `rst_n`). The reference counts in binary and converts to Gray.
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=4 | SIM_PASS | PASS / PASS | 30 / 304.0 um^2 |
| width=8 | SIM_PASS | PASS / PASS | 55 / 540.5 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

### Formal (phase 1)

- Properties: `tests/formal/orig/DW_cntr_gray_props.v` (port level, from the contract), harness `tests/formal/orig/DW_cntr_gray_fv.v`, settings `tests/formal/orig/DW_cntr_gray.formal.yaml`.
- What they check: rst_n asynchronous; priority init_n, load_n (data loaded as is), cen; a cen step is gray(bin(count) + 1) (own Gray/binary functions), wrapping from the last code to 0; every step changes exactly one bit. Covers: wrap, three steps, init over load, load over cen.
- Configurations: every manifest configuration: width = 4, 8.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_cntr_gray`): PROVEN (abc pdr) and COVERED at all both.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3 (`tests/controls.d/formal_cntr.yaml`): load_n over init_n, data converted from binary, `DW_inc_gray` returning binary — all caught.

## Example

```verilog
DW_cntr_gray #(.width(8)) u0 (
  .clk(clk), .rst_n(rst_n), .init_n(init_n), .load_n(load_n),
  .data(gray_data), .cen(cen), .count(count));
```
