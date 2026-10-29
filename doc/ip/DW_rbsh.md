# DW_rbsh — barrel shifter (rotator), preferred direction right

[Index](README.md) · [Family: Datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW_rbsh.v` (self-contained, no helpers) |
| ChipWare | [CW_rbsh](CW_rbsh.md) |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW_rbsh_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function

Rotates `A` right by `SH` positions. With `SH_TC = 0` `SH` is unsigned; with
`SH_TC = 1` it is two's complement and a negative amount rotates left by −SH.
Rotation amounts are taken mod `A_width`.

## Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 8 | width of `A` / `B` |
| `SH_width` | 3 | width of `SH` |

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | data |
| `SH` | input | `SH_width` | rotate amount |
| `SH_TC` | input | 1 | 1 = `SH` is two's complement |
| `B` | output | `A_width` | rotated data |

## Behaviour

- `SH_TC = 0`: `B` = `A` rotated right by `SH`.
- Negative amount (library-defined): `SH_TC = 1` and SH < 0 rotates left by the magnitude.
- Rotations are taken mod `A_width` (library-defined for large amounts).

## Implementation

- A log-depth rotator (stage k rotates left by 2^k mod A_width) on the magnitude; a right rotation is a left rotation of the bit-reversed word.

## Verification

- Spec: `DW_rbsh_chk` in `tests/spec/dp_chk.v`, written independently of the RTL (integer arithmetic, one-position-at-a-time loops, MSB-first scans, defining properties) and SAT-proven over all inputs at every manifest configuration except those under `sim_only` (4,000 random vectors).
- Netlist: formal equivalence of the circt-abc netlist with the RTL on SKY130 HD and Nangate45.

Manifest configurations (`tests/manifest.d/dp.yaml`); numbers are from the 2026-10-27 run (`results/summary.md`; `results/` is a local, uncommitted directory):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=8, SH_width=3 | PROVEN | PASS / PASS | 35 / 530.5 um² |
| A_width=12, SH_width=4 | PROVEN | PASS / PASS | 63 / 893.4 um² |
| A_width=32, SH_width=5 | PROVEN | PASS / PASS | 151 / 2733.9 um² |

Planted bugs (`tests/controls.d/dp.yaml`):

| file | mutation | config | result (2026-10-27) |
|---|---|---|---|
| `DW_rbsh.v` | rotates the wrong way (`left = ~neg`) | A_width=12, SH_width=4 | caught |

## Example

```verilog
DW_rbsh #(.A_width(8), .SH_width(3)) u0 (.A(A), .SH(SH), .SH_TC(SH_TC), .B(B));
```
