# CW_shiftdir — three-function shifter: logical left, logical right, arithmetic right

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_shiftdir.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_shiftdir.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-27 |

## Function
From ChipWare's public table: LEFT = 1 gives `Z = A << SH` (logical); LEFT = 0, TC = 0
gives `Z = A >> SH` (logical); LEFT = 0, TC = 1 gives `Z = A >>> SH` (arithmetic).
ChipWare-only interface: no public DesignWare template (`DW_shiftdir` returns nothing).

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
| `LEFT` | input | 1 | 1 = shift left, 0 = shift right |
| `TC` | input | 1 | right shifts: 1 = arithmetic (sign fill), 0 = logical |
| `Z` | output | `wA` | result |

## Behaviour
- Left shifts zero-fill; TC has no effect when LEFT = 1.
- Right shifts fill with `TC & A[wA-1]`.
- SH ≥ wA: left gives 0; right gives all fill bits (all sign bits when TC = 1, else 0).
- SH is unsigned.

## Implementation
- Right path: A extended with `TC & A[wA-1]` to 2·wA bits, logical right shift, low wA bits, saturated to all fill when SH ≥ wA; left path `A << SH`; LEFT selects.
- Bring-up bug (family page): right shift by twice the width or more returned 0 instead of all sign bits; fixed by saturating the amount.

## Verification
- Spec: `CW_shiftdir_chk` in `tests/spec/dp_chk.v`, an independent one-position-at-a-time shift loop over SH; `ok` proven constant 1 by SAT over all inputs.
- Netlist: circt-abc synthesis on SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wSH=3 | PROVEN | PASS / PASS | 71 / 425.4 um^2 |
| wA=12, wSH=5 | PROVEN | PASS / PASS | 110 / 823.3 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `CW_shiftdir.v`.

## Example
```verilog
CW_shiftdir #(.wA(8), .wSH(3)) u0 (.A(a), .SH(sh), .LEFT(left), .TC(tc), .Z(z));
```
