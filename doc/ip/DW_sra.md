# DW_sra — arithmetic shifter, preferred direction right

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_sra.v` (self-contained, no helpers) |
| ChipWare | [CW_sra](CW_sra.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_sra_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Arithmetic shift of `A`, preferred direction right. `SH_TC = 0`: `SH` is unsigned and `B = A >>> SH` (`A` read as two's complement, filled with its sign bit). `SH_TC = 1`: `SH` is two's complement and SH < 0 shifts left by −SH (zero fill).
Shifts of `A_width` or more leave only fill.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 8 | width of `A` / `B` |
| `SH_width` | 3 | width of `SH` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | data (two's complement for right shifts) |
| `SH` | input | `SH_width` | shift amount |
| `SH_TC` | input | 1 | 1 = `SH` is two's complement |
| `B` | output | `A_width` | shifted data |

## Behaviour

- Data sign (library-defined): the part has no `DATA_TC` input, so `A` is read as two's complement and right shifts fill with `A`'s MSB.
- Right shifts fill with `A`'s MSB; left shifts (`SH_TC = 1`, SH < 0) fill with zeros.
- Negative amount (library-defined): `SH_TC = 1` and a negative `SH` moves the other way by its magnitude.
- Large amounts (library-defined): shifts of `A_width` or more leave only fill (all sign bits for right shifts, 0 for left shifts).

## Implementation

- Right shift of the sign-extended 2·A_width word, with the amount saturated: a right shift of `A_width` or more gives all sign bits. Left shift is `A << mag`.
- Bring-up note (family page): the first spec run caught a bug where a right shift by twice the width or more returned 0 instead of all sign bits; fixed by saturating the amount.

## Verification

- Spec: `DW_sra_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, SH_width=3 | PROVEN | PASS / PASS | 37 / 317.8 um² |
| A_width=8, SH_width=5 | PROVEN | PASS / PASS | 51 / 361.6 um² |
| A_width=12, SH_width=4 | PROVEN | PASS / PASS | 75 / 568.0 um² |
| A_width=32, SH_width=6 | PROVEN | PASS / PASS | 366 / 3071.7 um² |

Planted bugs (`tests/controls.d/dp.yaml`): none target `DW_sra.v`.

## Example

```verilog
DW_sra #(.A_width(8), .SH_width(3)) u0 (.A(A), .SH(SH), .SH_TC(SH_TC), .B(B));
```
