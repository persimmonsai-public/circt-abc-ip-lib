# DW03_bictr_scnto — up/down counter with static count-to flag

[Index](README.md) · [Family: Interface compatibility (original blocks)](../compatibility.md)

| | |
|---|---|
| Family | orig |
| RTL | `rtl/dw/DW03_bictr_scnto.v` |
| ChipWare | [CW_bictr_scnto](CW_bictr_scnto.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW03_bictr_scnto_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

A `width`-bit up/down counter with the same controls as `DW03_updn_ctr` (asynchronous reset, synchronous load, count enable, direction). `tercnt` is high whenever `count` equals the static parameter `count_to`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | counter width |
| `count_to` | 8 | terminal count value compared with `count` (low `width` bits used) |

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
| `tercnt` | output | 1 | `count == count_to` |

## Behaviour

- Library-defined polarities: `reset` asynchronous active low (count = 0); `load` synchronous active low (count = `data`), with priority over `cen`; `up_dn = 1` counts up.
- Reaching `count_to` does not stop, reload or reset the counter; `tercnt` only flags equality. Counting wraps in both directions.
- `tercnt` compares against `count_to[width-1:0]` (the reference model uses `count_to % 2^width`), independently of direction.

## Implementation

- One `width`-bit register with an incrementer/decrementer and an equality comparator against the constant.

## Verification

- Spec: `tests/spec/seq_ref.v` module `DW03_bictr_scnto_ref`: an independent reference model compared cycle by cycle with the block by random simulation (manifest `kind: seq`, clock `clk`, reset `reset`).
- Netlist: Each config is synthesized through circt-abc for sky130hd and nangate45 and the netlist is checked against the RTL (`flow/equiv.py`), falling back to gate-level random simulation where SAT does not finish (`SKIPPED` = `sim_only`, `TIMEOUT` = 300 s SAT timeout, `BOUNDED(n)` = bounded check from reset).

Manifest configurations (`tests/manifest.yaml`), with results from the 2026-10-27 run (`results/summary.md`, a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, count_to=200 | SIM_PASS | PASS / PASS | 56 / 500.5 um^2 |
| width=4, count_to=9 | SIM_PASS | PASS / PASS | 27 / 230.2 um^2 |

Planted bugs (`flow/controls.py`):

- none target this block or the files it uses.

### Formal (phase 1)

- Properties: `tests/formal/orig/DW03_bictr_scnto_props.v` (port level, from the contract), harness `tests/formal/orig/DW03_bictr_scnto_fv.v`, settings `tests/formal/orig/DW03_bictr_scnto.formal.yaml`.
- What they check: reset (asynchronous); load over cen; count up / down with wrap, or hold — reaching count_to neither stops nor reloads; tercnt = (count == count_to[width-1:0]) in both directions. Covers: counting on past count_to both ways, wrap, a load.
- Configurations: every manifest configuration: (width, count_to) = (8, 200), (4, 9).
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW03_bictr_scnto`): PROVEN (abc pdr) and COVERED at all both.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2 (`tests/controls.d/formal_cntr.yaml`): counter stops at count_to, cen over load — both caught.

## Example

```verilog
DW03_bictr_scnto #(.width(8), .count_to(200)) u0 (
  .data(data), .up_dn(up_dn), .load(load_n), .cen(cen),
  .clk(clk), .reset(rst_n), .count(count), .tercnt(tercnt));
```
