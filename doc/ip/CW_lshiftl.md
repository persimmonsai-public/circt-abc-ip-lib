# CW_lshiftl — logical shift left, zero fill

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_lshiftl.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_lshiftl.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-27 |

## Function
`Z = A << SH` with zero fill. Shifts of wA or more give 0. ChipWare-only interface: no
public DesignWare template (`DW_lshiftl` returns nothing), so the name is native.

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
- Vacated positions are filled with 0.
- SH ≥ wA gives Z = 0 (shifts of the width or more leave only fill).

## Implementation
- One Verilog `<<` expression.

## Verification
- Spec: `CW_lshiftl_chk` in `tests/spec/dp_chk.v`, an independent one-position-at-a-time shift loop over SH; `ok` proven constant 1 by SAT over all inputs.
- Netlist: circt-abc synthesis on SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wSH=3 | PROVEN | PASS / PASS | 32 / 214.0 um^2 |
| wA=12, wSH=5 | PROVEN | PASS / PASS | 55 / 390.4 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `CW_lshiftl.v`.

## Example
```verilog
CW_lshiftl #(.wA(8), .wSH(3)) u0 (.A(a), .SH(sh), .Z(z));
```
