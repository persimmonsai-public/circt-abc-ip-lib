# DW_bc_2 — IEEE 1149.1 BC_2 output/control cell capturing its own output

[Index](README.md) · [Family: JTAG: TAP controllers and boundary-scan cells](../families/jtag.md)

| | |
|---|---|
| Family | jtag |
| RTL | `rtl/dw/DW_bc_2.v` (self-contained; no internal helpers) |
| ChipWare | [CW_bc_2](CW_bc_2.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_bc_2_inst.v (port descriptions from the chisel-chipware table `chipware/src/CW_bc_2.scala`) |
| Verification status | Not yet regressed (elaboration-checked only) |

## Function

Output or control boundary-scan cell (IEEE 1149.1 type BC_2). Unlike BC_1, it captures its own `data_out`, i.e. the value after the mode multiplexer, so in test mode it captures the update flop's value. The update flop drives `data_out` while `mode` = 1. The cell has no parameters and no reset.

## Parameters

None. The module has no parameters.

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `capture_clk` | input | 1 | clock of the capture/shift flop (rising edge) |
| `update_clk` | input | 1 | clock of the update flop (rising edge) |
| `capture_en` | input | 1 | capture/shift enable, active low: the capture/shift flop loads while capture_en = 0 |
| `update_en` | input | 1 | update enable, active high: the update flop loads while update_en = 1 |
| `shift_dr` | input | 1 | 1: shift (capture/shift flop loads si); 0: capture (loads the cell's capture value) |
| `mode` | input | 1 | 1: data_out = update flop; 0: data_out = data_in |
| `si` | input | 1 | serial input from the previous cell in the chain |
| `data_in` | input | 1 | data from the system logic / pin |
| `data_out` | output | 1 | data to the system logic / pin |
| `so` | output | 1 | serial output: the capture/shift flop |

## Behaviour

- Capture/shift flop (`so`): loads on the rising edge of `capture_clk` while `capture_en` = 0 (active low, as the ChipWare table says): `si` when `shift_dr` = 1, otherwise the cell's capture value (library-defined).
- Update flop: loads the capture/shift flop on the rising edge of `update_clk` while `update_en` = 1 (library-defined).
- Capture value: its own `data_out` (after the mode mux) (library-defined, family page).
- `data_out = mode ? update flop : data_in` (library-defined).
- No reset (the interface has none); flop contents after power-up are not specified.

## Implementation

- Two flops: `cap` (capture/shift, clocked by `capture_clk`) and `upd` (update, clocked by `update_clk`), plus combinational output multiplexers.
- `so` is the capture/shift flop directly.

## Verification

- Spec check: hook `mem:spec` (`flow/hooks/mem.py`, phased stimulus so clock edges never coincide with input changes) compares the RTL cycle by cycle with `DW_bc_2_ref` in `tests/spec/jtag_ref.v`, a thin wrapper around the shared cell model `bc_ref #(2)` that writes the capture source and output muxes as case statements on the cell number.
- Manifest (`tests/manifest.d/jtag.yaml`): clocks `capture_clk` (half-period 5) and `update_clk` (half-period 7); input bias `capture_en` 0.3, `shift_dr` 0.5, `update_en` 0.5.

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| default (no parameters) | not yet regressed | not yet regressed | not yet regressed |

- Planted bug (`tests/controls.d/jtag.yaml`), file `DW_bc_2.v`: `cap <= shift_dr ? si : (data_out);` → `... : (data_in);` — "BC_2 captures data_in instead of its own output". The spec check must fail.

### Formal (phase 2)

- Properties: `tests/formal/jtag/DW_bc_2_props.v` (port level, from the contract), harness `tests/formal/jtag/DW_bc_2_fv.v`, settings `tests/formal/jtag/DW_bc_2.formal.yaml`.
- What they check: so changes only on a rising capture_clk edge while capture_en = 0, to si when shift_dr = 1, else to its own data_out (after the mode mux); it holds otherwise; the update flop loads so (its value before a simultaneous capture edge) on a rising update_clk edge while update_en = 1, and holds otherwise; data_out = mode ? update : data_in. No reset: so is checked against its own previous value, the update flop against a ghost copy once it has been loaded (before that, only that it holds). Runs with `multiclock on`: capture_clk and update_clk (unrelated) are free and every input may change on every step; a flop samples its inputs of the step before its edge.
- Configurations: the single (parameterless) configuration.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_bc_2`): PROVEN (abc pdr) and COVERED.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 3, from `tests/controls.d/jtag.yaml`: captures data_in instead of its own output; from `tests/controls.d/formal_jtag.yaml`: update_en polarity, output mux select inverted — all caught.

## Example

```verilog
DW_bc_2 u0 (
  .capture_clk(capture_clk),
  .update_clk(update_clk),
  .capture_en(capture_en),
  .update_en(update_en),
  .shift_dr(shift_dr),
  .mode(mode),
  .si(si),
  .data_in(data_in),
  .data_out(data_out),
  .so(so)
);
```
