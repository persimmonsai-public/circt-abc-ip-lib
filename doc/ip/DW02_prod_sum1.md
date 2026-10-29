# DW02_prod_sum1 — multiply and add

[Index](README.md) · [Family: Datapath — sequential/pipelined arithmetic, shifters, misc datapath](../families/dp.md)

| | |
|---|---|
| Family | dp |
| RTL | `rtl/dw/DW02_prod_sum1.v`, `rtl/dw/DW02_mult.v` |
| ChipWare | none |
| Interface source | https://www.synopsys.com/dw/doc.php/doc/dwf/examples/DW02_prod_sum1_inst.v |
| Verification status | Regressed 2026-10-27 |

## Function
`SUM = A * B + C mod 2^SUM_width`. TC = 1 treats A and B as two's complement and
sign-extends the product; C is SUM_width bits wide, so its signedness does not matter
mod 2^SUM_width.

## Parameters
| Parameter | Default | Meaning |
|---|---|---|
| `A_width` | 5 | width of A |
| `B_width` | 5 | width of B |
| `SUM_width` | 11 | width of C and SUM |

## Ports
| Port | Direction | Width | Meaning |
|---|---|---|---|
| `A` | input | `A_width` | multiplicand |
| `B` | input | `B_width` | multiplier |
| `C` | input | `SUM_width` | addend |
| `TC` | input | 1 | 1 = A, B two's complement; 0 = unsigned |
| `SUM` | output | `SUM_width` | A·B + C mod 2^SUM_width |

## Behaviour
- SUM = A·B + C mod 2^SUM_width; C's signedness is irrelevant at that width (library-defined).
- No overflow indication; the result wraps.

## Implementation
- `DW02_mult` product, sign- or zero-extended to max(SUM_width, A_width + B_width) + 1 bits, one adder with C.

## Verification
- Spec: `DW02_prod_sum1_chk` in `tests/spec/dp_chk.v` (signed integer `x*y + C`), SAT-proven except the widest configuration (`sim_only`).
- Netlist: SKY130 HD and Nangate45, formal equivalence; `SKIPPED/SIM_PASS` for `sim_only`.

Numbers from the 2026-10-27 run (`results/summary.md`, local and uncommitted):

| config | spec | netlist (sky130hd / nangate45) | cells/area sky130hd |
|---|---|---|---|
| A_width=5, B_width=5, SUM_width=11 | PROVEN | PASS / PASS | 160 / 1082.3 um^2 |
| A_width=4, B_width=6, SUM_width=14 | PROVEN | PASS / PASS | 185 / 1255.0 um^2 |
| A_width=8, B_width=8, SUM_width=12 | PROVEN | PASS / PASS | 297 / 2194.6 um^2 |
| A_width=12, B_width=12, SUM_width=26 | SIM_PASS | SKIPPED/SIM_PASS / SKIPPED/SIM_PASS | 1058 / 7544.7 um^2 |

- Planted bugs: none in `tests/controls.d/dp.yaml` target `DW02_prod_sum1.v`.

## Example
```verilog
DW02_prod_sum1 #(.A_width(5), .B_width(5), .SUM_width(11)) u0 (
  .A(a), .B(b), .C(c), .TC(tc), .SUM(sum));
```
