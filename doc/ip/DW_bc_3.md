# DW_bc_3 — IEEE 1149.1 BC_3 input cell without update stage

[Index](README.md) · [Family: JTAG: TAP controllers and boundary-scan cells](../families/jtag.md)

| | |
|---|---|
| Family | jtag |
| RTL | `rtl/dw/DW_bc_3.v` (self-contained; no internal helpers) |
| ChipWare | [CW_bc_3](CW_bc_3.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_bc_3_inst.v (port descriptions from the chisel-chipware table `chipware/src/CW_bc_3.scala`) |
| Verification status | Not yet regressed (elaboration-checked only) |

## Function

Input boundary-scan cell without an update stage (IEEE 1149.1 type BC_3). It captures `data_in` or shifts `si`; in test mode (`mode` = 1) `data_out` is driven directly from the capture/shift flop, so it changes while shifting. The cell has no parameters and no reset.

## Parameters

None. The module has no parameters.

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `capture_clk` | input | 1 | clock of the capture/shift flop (rising edge) |
| `capture_en` | input | 1 | capture/shift enable, active low: the capture/shift flop loads while capture_en = 0 |
| `shift_dr` | input | 1 | 1: shift (capture/shift flop loads si); 0: capture (loads the cell's capture value) |
| `mode` | input | 1 | 1: data_out = capture/shift flop; 0: data_out = data_in |
| `si` | input | 1 | serial input from the previous cell in the chain |
| `data_in` | input | 1 | data from the system logic / pin |
| `data_out` | output | 1 | data to the system logic / pin |
| `so` | output | 1 | serial output: the capture/shift flop |

## Behaviour

- Capture/shift flop (`so`): loads on the rising edge of `capture_clk` while `capture_en` = 0 (active low, as the ChipWare table says): `si` when `shift_dr` = 1, otherwise the cell's capture value (library-defined).
- No update flop and no `update_clk` / `update_en` ports.
- Capture value: `data_in` (library-defined, family page).
- `data_out = mode ? capture/shift flop : data_in` (library-defined).
- No reset (the interface has none); flop contents after power-up are not specified.

## Implementation

- One flop: `cap` (capture/shift, clocked by `capture_clk`), plus a combinational output path.
- `so` is the capture/shift flop directly.

## Verification

- Spec check: hook `mem:spec` (`flow/hooks/mem.py`, phased stimulus so clock edges never coincide with input changes) compares the RTL cycle by cycle with `DW_bc_3_ref` in `tests/spec/jtag_ref.v`, a thin wrapper around the shared cell model `bc_ref #(3)` that writes the capture source and output muxes as case statements on the cell number.
- Manifest (`tests/manifest.d/jtag.yaml`): clock `capture_clk`; input bias `capture_en` 0.3, `shift_dr` 0.5.

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| default (no parameters) | not yet regressed | not yet regressed | not yet regressed |

- Planted bugs: none in `tests/controls.d/jtag.yaml` target DW_bc_3 or `DW_bc_3.v`.

### Formal (phase 2)

- Properties: `tests/formal/jtag/DW_bc_3_props.v` (port level, from the contract), harness `tests/formal/jtag/DW_bc_3_fv.v`, settings `tests/formal/jtag/DW_bc_3.formal.yaml`.
- What they check: so changes only on a rising capture_clk edge while capture_en = 0, to si when shift_dr = 1, else to data_in; it holds otherwise; data_out = mode ? so : data_in (no update stage). No reset: so is checked against its own previous value; there is no update flop. Runs with `multiclock on`: capture_clk are free and every input may change on every step; a flop samples its inputs of the step before its edge.
- Configurations: the single (parameterless) configuration.
- Result (2026-10-27, `tools/formal/run.sh python3 flow/formal.py DW_bc_3`): PROVEN (abc pdr) and COVERED.
- Planted bugs checked against the properties (`flow/controls.py --formal`): 2, from `tests/controls.d/formal_jtag.yaml`: mode ignored, capture_en ignored — all caught.

## Example

```verilog
DW_bc_3 u0 (
  .capture_clk(capture_clk),
  .capture_en(capture_en),
  .shift_dr(shift_dr),
  .mode(mode),
  .si(si),
  .data_in(data_in),
  .data_out(data_out),
  .so(so)
);
```
