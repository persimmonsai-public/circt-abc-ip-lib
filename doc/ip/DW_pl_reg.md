# DW_pl_reg — pipeline register with a per-stage enable

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_pl_reg.v` (self-contained, no helpers) |
| ChipWare | [CW_pl_reg](CW_pl_reg.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_pl_reg_inst.v |
| Verification status | Regressed 2026-10-28 |

## Function

A chain of N = in_reg + (stages − 1) + out_reg registers: `data_out` is
`data_in` delayed by N enabled clock edges, with one enable bit per register.
N = 0 is a wire. The DW template declares `enable` as `[stages+out_reg-2:0]`
with in_reg = 0; the ChipWare wrapper CW_pl_reg uses `stages-1+in_reg+out_reg`
bits.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | data width |
| `in_reg` | 0 | 1 adds one register to the chain |
| `stages` | 4 | stages − 1 registers in the chain |
| `out_reg` | 0 | 1 adds one register to the chain |
| `rst_mode` | 0 | 0 = asynchronous, 1 = synchronous reset (`rst_n` active low) |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `clk` | input | 1 | clock |
| `rst_n` | input | 1 | reset, active low |
| `enable` | input | `stages-1+in_reg+out_reg` (declared `[stages-2+in_reg+out_reg:0]`) | `enable[i]` loads register i |
| `data_in` | input | `width` | data in |
| `data_out` | output | `width` | data out (register N − 1, or `data_in` when N = 0) |

## Behaviour

- Enables (library-defined): `enable[i]` loads register i (register 0 from `data_in`, register i from register i − 1). A register whose enable is low holds, so data behind it stalls while data ahead moves on.
- `rst_mode` (library-defined; the ChipWare table gives both the encoding and the clear): 0 = asynchronous, 1 = synchronous, `rst_n` active low; reset clears every register to 0 regardless of `enable`.
- `in_reg` / `out_reg` (library-defined): each only adds a register to the chain; the chain is the same whichever flag supplies it. Both may be 1 (the ChipWare table forbids that for CW_pl_reg; the wrapper does not check).
- N = 0 (`stages = 1`, `in_reg = out_reg = 0`): `data_out = data_in`. The `enable` declaration then reads `[-1:0]` (in Verilog a 2-bit port, bits −1 and 0); the RTL never reads it in that case.

## Implementation

- One `N*width`-bit register vector; each register takes its predecessor (or `data_in`) when its enable is high, otherwise holds.
- Since circt-abc's default flow does not retime ([retiming](../retiming.md)), where logic sits relative to the registers is the instantiating design's choice.

## Verification

- Spec: `DW_pl_reg_ref` in `tests/spec/dp_ref.v` (an array updated last stage first), random simulation; no spec hook.
- Manifest configurations (`tests/manifest.d/dp.yaml`), regressed 2026-10-28:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| width=8, in_reg=0, stages=4, out_reg=0, rst_mode=0 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 49 / 870.8 um² |
| width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 | SIM_PASS | BOUNDED(8)/SIM_PASS / BOUNDED(8)/SIM_PASS | 49 / 625.6 um² |
| width=12, in_reg=0, stages=1, out_reg=1, rst_mode=0 | SIM_PASS | PASS / PASS | 25 / 435.4 um² |
| width=4, in_reg=1, stages=1, out_reg=0, rst_mode=1 | SIM_PASS | PASS / PASS | 11 / 127.6 um² |
| width=3, in_reg=0, stages=1, out_reg=0, rst_mode=0 (N = 0, a wire) | SIM_PASS | PASS / PASS | 0 / 0.0 um² |

Planted bugs (`tests/controls.d/dp.yaml`), not yet run through `flow/controls.py`:

| file | mutation | config |
|---|---|---|
| `DW_pl_reg.v` | every stage loads on `enable[0]` | width=5, in_reg=1, stages=3, out_reg=1, rst_mode=1 |

### Formal (phase 2)

- Properties: `tests/formal/dp/DW_pl_reg_props.v` (port level, from the contract), harness `tests/formal/dp/DW_pl_reg_fv.v`, settings `tests/formal/dp/DW_pl_reg.formal.yaml`.
- What they check: N = in_reg + stages − 1 + out_reg registers (N = 0: `data_out = data_in`); one arbitrary word loaded into register 0 is followed through the chain under arbitrary per-register enables (it moves from register i to i + 1 on `enable[i+1]`, is lost when register i reloads first) and must be `data_out` exactly when it sits in register N − 1, so data behind a low enable stalls while data ahead moves on; `data_out` holds while `enable[N−1]` is low; reset clears every register (ghost "known zero" bits: `data_out` = 0 until non-reset data reaches the last register); rst_mode 0 forces `data_out` = 0 while `rst_n` is low (asynchronous), rst_mode 1 only at the edge.
- Configurations: the five manifest ones, {8, 0, 4, 0, 0}, {5, 1, 3, 1, 1}, {12, 0, 1, 1, 0}, {4, 1, 1, 0, 1}, {3, 0, 1, 0, 0}, plus {3, 1, 4, 1, 0} (width, in_reg, stages, out_reg, rst_mode): N = 0, 1, 3, 4, 5, both rst_modes, in_reg and out_reg alone and together.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_pl_reg`): PROVEN (abc pdr, no helper invariants) and COVERED at all six.
- Planted bugs checked against the properties (`flow/controls.py --formal`, `tests/controls.d/formal_pipe.yaml`, `tests/controls.d/dp.yaml`): 6: every stage loading on enable[0] (`dp.yaml`), asynchronous reset made synchronous, rst_mode encoding swapped, out_reg register missing, output taken from the first register, a register with a low enable loading anyway — all caught.

## Example

```verilog
DW_pl_reg #(.width(8), .in_reg(0), .stages(4), .out_reg(0), .rst_mode(0))
  u0 (.clk(clk), .rst_n(rst_n), .enable(enable[2:0]),
      .data_in(data_in), .data_out(data_out));
```
