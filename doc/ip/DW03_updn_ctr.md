# DW03_updn_ctr — up/down counter with load and terminal count

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW03_updn_ctr.v` |
| ChipWare | [CW_updn_ctr](CW_updn_ctr.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_updn_ctr_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `width`-bit wrapping up/down counter with asynchronous reset, synchronous load and count enable. `tercnt` flags the terminal count for the current direction: all ones when counting up, zero when counting down.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `data` | input | `width` | load value |
| `up_dn` | input | 1 | 1 counts up, 0 counts down |
| `load` | input | 1 | synchronous load, active low |
| `cen` | input | 1 | count enable, active high |
| `clk` | input | 1 | clock (rising edge) |
| `reset` | input | 1 | asynchronous reset, active low |
| `count` | output | `width` | counter value |
| `tercnt` | output | 1 | terminal count: `count` all ones with `up_dn = 1`, or zero with `up_dn = 0` |

## Behaviour

- Library-defined polarities: `reset` asynchronous active low (count = 0); `load` synchronous active low (count = `data`), with priority over `cen`; `up_dn = 1` counts up. The RTL notes these follow common usage because the datasheet is not public.
- Counting wraps in both directions.
- `tercnt` is combinational from `count` and `up_dn`.

## Implementation

- One `width`-bit register with an incrementer/decrementer; `tercnt` is an AND/NOR reduction selected by `up_dn`.

## Verification

- Spec: `tests/spec/seq_ref.v` module `DW03_updn_ctr_ref`: an independent reference model compared cycle by cycle with the block by random simulation (manifest `kind: seq`, clock `clk`, reset `reset`).
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8 | SIM_PASS | PASS / PASS | 60 / 480.5 um^2 |
| width=16 | SIM_PASS | PASS / PASS | 121 / 1014.7 um^2 |

Planted bugs (`flow/controls.py`):

- Spec: `DW03_updn_ctr.v`, config width=8: `else if (!load) cnt <= data;` changed to `else if (load) cnt <= data;` ("load polarity").
- Netlist: one gate swapped in the sky130hd netlist of config `width8` (NETLIST_BUGS).

### Formal (phase 1)

- Properties: `tests/formal/orig/DW03_updn_ctr_props.v` (port level, from the contract), harness `tests/formal/orig/DW03_updn_ctr_fv.v`, settings `tests/formal/orig/DW03_updn_ctr.formal.yaml`.
- What they check: reset (asynchronous: count = 0 while low and after); load over cen; count up / down by one with wrap, or hold, as a one-step rule on the ports; tercnt = all ones up / zero down. Covers: wrap both ways, a load, tercnt in both directions.
- Configurations: every manifest configuration: width = 8, 16.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_updn_ctr`): PROVEN (abc pdr) and COVERED at all both.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3: load polarity (inline in `flow/controls.py`), tercnt terminal values swapped, down count saturating at 0 (`tests/controls.d/formal_cntr.yaml`) — all caught.

## Example

```verilog
DW03_updn_ctr #(.width(8)) u0 (
  .data(data), .up_dn(up_dn), .load(load_n), .cen(cen),
  .clk(clk), .reset(rst_n), .count(count), .tercnt(tercnt));
```
