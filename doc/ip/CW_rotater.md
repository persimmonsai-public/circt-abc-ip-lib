# CW_rotater — rotate right

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_rotater.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_rotater.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-27 |

## Function
`Z` = A rotated right by SH positions, SH taken mod wA. ChipWare-only interface: no public
DesignWare template (`DW_rotater` returns nothing).

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `wA` | 2 | data width |
| `wSH` | 1 | shift-amount width |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `wA` | data |
| `SH` | input | `wSH` | shift amount, unsigned |
| `Z` | output | `wA` | result |

## Behaviour
- Rotation amount is SH mod wA (rotations are taken mod the width).
- SH is unsigned.

## Implementation
- Bit-reverses A, rotates left with the same structure as CW_rotatel (wSH mux stages; stage k rotates by 2^k mod wA when SH[k] = 1 (a `{st, st}` doubled vector and a part-select)), then bit-reverses the result (right rotation = reversed left rotation).

## Verification
- Spec: `CW_rotater_chk` in `tests/spec/dp_chk.v`, an independent one-position-at-a-time shift loop over SH; `ok` proven constant 1 by SAT over all inputs.
- Netlist: circt-abc synthesis on SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wSH=3 | PROVEN | PASS / PASS | 17 / 270.3 um^2 |
| wA=12, wSH=5 | PROVEN | PASS / PASS | 68 / 634.4 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `CW_rotater.v`.

## Example
```verilog
CW_rotater #(.wA(8), .wSH(3)) u0 (.A(a), .SH(sh), .Z(z));
```
