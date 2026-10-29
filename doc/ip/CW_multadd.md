# CW_multadd — multiply-add with separate operand and result widths

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/cw/CW_multadd.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | none |
| Interface source | chisel-chipware interface table `chipware/src/CW_multadd.scala` (no DesignWare template) |
| Verification status | Not yet regressed (elaboration-checked only) |

## Function
`Z = A * B + C mod 2^wZ`. TC = 1 treats A, B and C as two's complement, each
sign-extended; TC = 0 treats all as unsigned (zero-extended). ChipWare-only interface:
DW02_prod_sum1 has a single C/SUM width, so there is no DesignWare equivalent with these
ports.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `wA` | 8 | width of A |
| `wB` | 8 | width of B |
| `wC` | 16 | width of C |
| `wZ` | 16 | width of Z |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `wA` | multiplicand |
| `B` | input | `wB` | multiplier |
| `C` | input | `wC` | addend |
| `TC` | input | 1 | 1 = two's complement, 0 = unsigned |
| `Z` | output | `wZ` | A·B + C mod 2^wZ |

## Behaviour
- Z = A·B + C mod 2^wZ (library-defined).
- TC = 1: A, B and C are each sign-extended; TC = 0: all zero-extended (library-defined).
- No overflow indication; the result wraps.

## Implementation
- `DW02_mult #(wA, wB)` product, sign- or zero-extended together with C to max(wA+wB, wC, wZ) + 1 bits, one adder, low wZ bits taken.

## Verification
- Spec: `CW_multadd_chk` in `tests/spec/dp_chk.v` (wide signed integer model `x*y + c`); per the manifest, SAT is planned for every configuration except the widest (`sim_only`, random simulation). Not yet run.
- Not yet through `flow/regress.py` or `flow/controls.py` (family page, "Added since that run").

Manifest configurations (`tests/manifest.d/dp.yaml`), not yet regressed:

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| wA=8, wB=8, wC=16, wZ=16 | not yet regressed | not yet regressed | — |
| wA=4, wB=6, wC=5, wZ=12 | not yet regressed | not yet regressed | — |
| wA=6, wB=5, wC=14, wZ=9 | not yet regressed | not yet regressed | — |
| wA=3, wB=3, wC=3, wZ=3 | not yet regressed | not yet regressed | — |
| wA=12, wB=12, wC=24, wZ=24 (`sim_only`) | not yet regressed | not yet regressed | — |

- Planted bug (`tests/controls.d/dp.yaml`, file `cw/CW_multadd.v`, wA=4, wB=6, wC=5, wZ=12): "C never sign-extended". `flow/controls.py` copies `rtl/cw` and points `CIP_CW_DIR` at the copy. Not yet run.

## Example
```verilog
CW_multadd #(.wA(8), .wB(8), .wC(16), .wZ(16)) u0 (.A(a), .B(b), .C(c), .TC(tc), .Z(z));
```
