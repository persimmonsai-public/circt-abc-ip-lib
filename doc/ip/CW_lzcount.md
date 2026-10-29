# CW_lzcount — leading-zero counter with all-zero flag

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_lzcount.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_lzcount.scala` (no DesignWare template) |
| Verification status | Regressed 2026-10-27 |

## Function
`Z` is the number of leading zeros of `A`, truncated to wZ bits; `All0 = (A == 0)`. There is
no DesignWare counterpart with these ports, so the name is native.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `wA` | 2 | input width |
| `wZ` | 1 | count width |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `wA` | input vector |
| `Z` | output | `wZ` | leading-zero count, truncated to wZ bits |
| `All0` | output | 1 | 1 when A = 0 |

## Behaviour
- A = 0: Z = wA truncated to wZ bits, All0 = 1 (library-defined).
- The count is truncated to wZ bits for any A (low wZ bits of the count).

## Implementation
- Combinational `always @*` loop: starts at wA and overwrites with wA − 1 − i for every set bit i in ascending order, so the highest set bit wins.

## Verification
- Spec: `CW_lzcount_chk` in `tests/spec/dp_chk.v` (MSB-first scan counting zeros), SAT-proven over all inputs.
- Netlist: SKY130 HD and Nangate45, formal equivalence with the RTL.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wZ=4 | PROVEN | PASS / PASS | 16 / 80.1 um^2 |
| wA=12, wZ=3 | PROVEN | PASS / PASS | 22 / 107.6 um^2 |
| wA=32, wZ=6 | PROVEN | PASS / PASS | 64 / 340.3 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `cw/CW_lzcount.v`.

## Example
```verilog
CW_lzcount #(.wA(8), .wZ(4)) u0 (.A(a), .Z(z), .All0(all0));
```
