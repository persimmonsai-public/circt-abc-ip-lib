# CW_ashiftr — arithmetic shift right, sign fill

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_ashiftr.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_ashiftr.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-27 |

## Function
`Z = A >>> SH`: A's MSB is copied into every vacated position. Shifts of wA or more give
all copies of the MSB. ChipWare-only interface: no public DesignWare template
(`DW_ashiftr` returns nothing).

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
- A is treated as two's complement: vacated positions take A[wA-1].
- SH ≥ wA gives Z = {wA{A[wA-1]}} (shifts of the width or more leave only fill).
- SH is unsigned (no SH_TC input).

## Implementation
- Sign-extend A to 2·wA bits, logical right shift, take the low wA bits; a separate compare forces all-sign-bits when SH ≥ wA.
- Bring-up bug (family page): a right shift by twice the width or more returned 0 instead of all sign bits; fixed by saturating the amount; in the current RTL the `SH >= wA` compare covers that case.

## Verification
- Spec: `CW_ashiftr_chk` in `tests/spec/dp_chk.v`, an independent one-position-at-a-time shift loop over SH; `ok` proven constant 1 by SAT over all inputs.
- Netlist: circt-abc synthesis on SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wSH=3 | PROVEN | PASS / PASS | 30 / 201.4 um^2 |
| wA=12, wSH=4 | PROVEN | PASS / PASS | 51 / 425.4 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `CW_ashiftr.v`.

## Example
```verilog
CW_ashiftr #(.wA(8), .wSH(3)) u0 (.A(a), .SH(sh), .Z(z));
```
