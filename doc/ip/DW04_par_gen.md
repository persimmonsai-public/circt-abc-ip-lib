# DW04_par_gen — parity generator/checker

[Index](README.md) · [Family: Coding (CRC, LFSR, parity/ECC, 8b/10b, arbiters)](../families/code.md)

| | |
|---|---|
| Family | code |
| RTL | `rtl/dw/DW04_par_gen.v` |
| ChipWare | [CW_par_gen](CW_par_gen.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW04_par_gen_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Generates the even or odd parity bit of `datain`. With `par_type = 0`, `datain` plus `parity` hold an even number of ones; with `par_type = 1`, an odd number.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `width` | 8 | width of `datain` |
| `par_type` | 1 | 0 = even parity, 1 = odd parity |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `datain` | input | `width` | data |
| `parity` | output | 1 | parity bit |

## Behaviour

- `par_type = 0`: `parity = ^datain` (even); `par_type = 1`: `parity = ~^datain` (odd) — library-defined encoding.
- Naming: the scope asked for "DW_par_gen?"; `DW_par_gen_inst.v`, `DW01_par_gen_inst.v` and `DW_parity_inst.v` do not exist (HTTP 404), `DW04_par_gen_inst.v` does, so this block carries the `DW04_` name.

## Implementation

- One XOR reduction, inverted when `par_type != 0`; combinational.

## Verification

- Spec: SAT against `DW04_par_gen_chk` (`tests/spec/code_chk.v`); PROVEN over all inputs.

Numbers from the 2026-10-27 regression run (`results/summary.md`; `results/` is local and not committed).

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| `width=8, par_type=1` | PROVEN | PASS / PASS | 8 / 61.3 um^2 |
| `width=1, par_type=0` | PROVEN | PASS / PASS | 0 / 0.0 um^2 |
| `width=33, par_type=0` | PROVEN | PASS / PASS | 28 / 305.3 um^2 |

Planted bugs (`tests/controls.d/code.yaml`):

- `DW04_par_gen.v`, config `width=8, par_type=1`: "parity type inverted" — caught by the spec check (FAIL).

## Example

```verilog
DW04_par_gen #(.width(8), .par_type(1)) u_par (.datain(d), .parity(p));
```
